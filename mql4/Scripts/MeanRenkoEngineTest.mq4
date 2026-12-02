//+------------------------------------------------------------------+
//|                                           MeanRenkoEngineTest.mq4 |
//|                                                     Internal use |
//| Runs the brick engine on hand-computed cases and writes the       |
//| results to MQL4\Files\MeanRenkoEngineTest.txt.                    |
//+------------------------------------------------------------------+
#property strict
#include <MeanRenko/Engine.mqh>

int g_pass=0;
int g_fail=0;
int g_out=-1;

void Log(const string s)
  {
   Print(s);
   if(g_out>=0)
      FileWriteString(g_out,s+"\r\n");
  }

void Eq(const string name,const long got,const long want)
  {
   if(got==want)
      g_pass++;
   else
     {
      g_fail++;
      Log(StringFormat("FAIL %s: got %I64d, want %I64d",name,got,want));
     }
  }

void Brick(const string name,const MRBrick &b,const long o,const long h,const long l,const long c)
  {
   Eq(name+".o",b.o,o);
   Eq(name+".h",b.h,h);
   Eq(name+".l",b.l,l);
   Eq(name+".c",b.c,c);
  }

void OnStart()
  {
   g_out=FileOpen("MeanRenkoEngineTest.txt",FILE_WRITE|FILE_TXT|FILE_ANSI);
   CMeanRenko e;
   datetime t0=D'2026.12.01 10:00:00';

   // Strict trigger, start on the half-brick grid, open at the middle, volume split.
   e.Setup(20);
   e.Begin();
   e.Price(100003,t0,true);
   Eq("grid.start",e.cur.o,100000);
   e.Price(100020,t0+5,true);
   Eq("strict.equalDoesNotClose",e.updCount,0);
   e.Price(100021,t0+6,true);
   e.End(9,9);
   Eq("strict.beyondCloses",e.updCount,1);
   Eq("buy.closed",e.upd[0].buy,4);
   Eq("buy.open",e.cur.buy,5);
   Eq("buy.liveNotEstimated",e.cur.flags,0);
   Brick("up",e.upd[0],100000,100020,100000,100020);
   Eq("up.time",e.upd[0].time,t0);
   Eq("up.flags",e.upd[0].flags,0);
   Eq("volume.closed",e.upd[0].ticks,4);
   Eq("volume.open",e.cur.ticks,5);
   Eq("mean.open",e.cur.o,100010);
   Eq("mean.time",e.cur.time,t0+6);
   Eq("open.high",e.cur.h,100021);

   // Reversal: same distance from the middle, wick kept on the open side, close capped.
   e.Begin();
   e.Price(99989,t0+10,true);
   e.End(0,0);
   Eq("reversal.count",e.updCount,1);
   Brick("reversal",e.upd[0],100010,100021,99990,99990);
   Eq("reversal.nextOpen",e.cur.o,100000);
   Eq("reversal.nextLow",e.cur.l,99989);

   // One price jumping eight bricks: one second apart, bricks opened by the jump flagged as gap.
   e.Begin();
   e.Price(100100,t0+20,true);
   e.End(17,0);
   Eq("jump.count",e.updCount,8);
   Eq("jump.sell.buy",e.upd[3].buy+e.cur.buy,0);
   Brick("jump.first",e.upd[0],100000,100020,99989,100020);
   Eq("jump.first.flags",e.upd[0].flags,0);
   Eq("jump.first.time",e.upd[0].time,t0+10);
   for(int i=1; i<8; i++)
     {
      Brick(StringFormat("jump.%d",i),e.upd[i],100000+i*10,100020+i*10,100000+i*10,100020+i*10);
      Eq(StringFormat("jump.%d.flags",i),e.upd[i].flags,MR_FLAG_GAP);
      Eq(StringFormat("jump.%d.time",i),e.upd[i].time,t0+19+i);
      Eq(StringFormat("jump.%d.ticks",i),e.upd[i].ticks,1);
     }
   Eq("jump.open.o",e.cur.o,100080);
   Eq("jump.open.time",e.cur.time,t0+27);
   Eq("jump.open.ticks",e.cur.ticks,9);
   Eq("jump.open.c",e.cur.c,100100);

   // Bullish candle path: O-L-H-C.
   datetime t1=D'2026.12.01 11:00:00';
   e.Setup(20);
   e.Candle(t1,100000,100030,99975,100025,100,false);
   Eq("bull.count",e.updCount,3);
   Brick("bull.0",e.upd[0],100000,100000,99980,99980);
   Brick("bull.1",e.upd[1],99990,100010,99975,100010);
   Brick("bull.2",e.upd[2],100000,100020,100000,100020);
   Eq("bull.2.time",e.upd[2].time,t1+2);
   Eq("bull.volume",e.upd[0].ticks+e.upd[1].ticks+e.upd[2].ticks+e.cur.ticks,100);
   Eq("bull.volume.each",e.upd[1].ticks,25);
   Eq("bull.open.c",e.cur.c,100025);
   Eq("bull.flags",e.upd[1].flags,MR_FLAG_FLOW_EST);
   // Close 50 of the 55-point range above the low: round(100 * 50 / 55) = 91 buying, split 22/22/22/25.
   Eq("bull.buy.each",e.upd[1].buy,22);
   Eq("bull.buy.open",e.cur.buy,25);
   Eq("bull.buy.total",e.upd[0].buy+e.upd[1].buy+e.upd[2].buy+e.cur.buy,91);

   // Bearish candle path: O-H-L-C.
   e.Setup(20);
   e.Candle(t1,100000,100025,99970,99975,0,false);
   Eq("bear.count",e.updCount,3);
   Eq("bear.0.c",e.upd[0].c,100020);
   Brick("bear.1",e.upd[1],100010,100025,99990,99990);
   Eq("bear.2.c",e.upd[2].c,99980);
   Eq("bear.open.l",e.cur.l,99970);

   // Doji follows the bullish path.
   e.Setup(20);
   e.Candle(t1,100000,100025,99975,100000,0,false);
   Eq("doji.count",e.updCount,3);
   Eq("doji.0.c",e.upd[0].c,99980);
   Eq("doji.1.c",e.upd[1].c,100010);
   Eq("doji.2.c",e.upd[2].c,100020);

   // Coarse candles flag their bricks, and a candle open gapping over bricks flags them as gap.
   e.Setup(20);
   e.Candle(t1,100000,100000,100000,100000,1,false);
   e.Candle(t1+60,100100,100100,100100,100100,7,true);
   Eq("coarse.count",e.updCount,8);
   Eq("coarse.first.flags",e.upd[0].flags,MR_FLAG_COARSE|MR_FLAG_FLOW_EST);
   Eq("coarse.gap.flags",e.upd[1].flags,MR_FLAG_COARSE|MR_FLAG_GAP|MR_FLAG_FLOW_EST);
   // A candle with no range splits its volume evenly: 7 / 2 = 3 buying.
   Eq("flat.buy.total",e.upd[0].buy+e.upd[1].buy+e.upd[2].buy+e.upd[3].buy+e.upd[4].buy+e.upd[5].buy+e.upd[6].buy+e.upd[7].buy+e.cur.buy,3);

   // Price that only touches levels inside a candle never closes a brick.
   e.Setup(20);
   e.Candle(t1,100000,100020,99980,100000,5,false);
   Eq("touch.count",e.updCount,0);
   Eq("touch.h",e.cur.h,100020);
   Eq("touch.l",e.cur.l,99980);

   Classic();

   Log(StringFormat("RESULT: %d passed, %d failed",g_pass,g_fail));
   if(g_out>=0)
      FileClose(g_out);
  }

// Classic Renko: a brick needs a full brick beyond the previous one, so continuing takes one brick
// and reversing two. The grid is whole bricks from zero, and wicks keep the real extremes.
void Classic()
  {
   CMeanRenko e;
   e.type=BRICK_CLASSIC;
   e.Setup(20);
   datetime t0=D'2026.12.01 12:00:00';
   e.Begin();
   e.Price(100003,t0,true);
   Eq("classic.grid.start",e.cur.o,100000);
   e.Price(100020,t0+1,false);
   Eq("classic.strict.equalDoesNotClose",e.updCount,0);
   e.Price(100021,t0+2,false);
   e.End(0,0);
   Eq("classic.first.count",e.updCount,1);
   Brick("classic.first",e.upd[0],100000,100020,100000,100020);
   Eq("classic.next.open",e.cur.o,100020);
   Eq("classic.next.time",e.cur.time,t0+2);

   // Continuing up takes one more brick from the close.
   e.Begin();
   e.Price(100040,t0+3,false);
   Eq("classic.continue.equalDoesNotClose",e.updCount,0);
   e.Price(100041,t0+4,false);
   e.End(0,0);
   Eq("classic.continue.count",e.updCount,1);
   Brick("classic.continue",e.upd[0],100020,100040,100020,100040);
   Eq("classic.continue.nextOpen",e.cur.o,100040);

   // Reversing takes two bricks: below the previous brick's open. The wick keeps the real high.
   e.Begin();
   e.Price(100025,t0+5,false);
   e.Price(100000,t0+6,false);
   Eq("classic.reverse.equalDoesNotClose",e.updCount,0);
   e.Price(99999,t0+7,false);
   e.End(0,0);
   Eq("classic.reverse.count",e.updCount,1);
   Brick("classic.reverse",e.upd[0],100020,100041,100000,100000);
   Eq("classic.reverse.flags",e.upd[0].flags,0);
   Eq("classic.reverse.nextOpen",e.cur.o,100000);
   Eq("classic.reverse.nextHigh",e.cur.h,100000);
   Eq("classic.reverse.nextLow",e.cur.l,99999);

   // A jump of three bricks: the first was traded inside its body, the two after it are gaps.
   e.Begin();
   e.Price(99930,t0+10,true);
   e.End(3,0);
   Eq("classic.jump.count",e.updCount,3);
   Brick("classic.jump.0",e.upd[0],100000,100000,99980,99980);
   Brick("classic.jump.1",e.upd[1],99980,99980,99960,99960);
   Brick("classic.jump.2",e.upd[2],99960,99960,99940,99940);
   Eq("classic.jump.0.flags",e.upd[0].flags,0);
   Eq("classic.jump.1.flags",e.upd[1].flags,MR_FLAG_GAP);
   Eq("classic.jump.2.flags",e.upd[2].flags,MR_FLAG_GAP);
   Eq("classic.jump.0.time",e.upd[0].time,t0+7);
   Eq("classic.jump.1.time",e.upd[1].time,t0+10);
   Eq("classic.jump.2.time",e.upd[2].time,t0+11);
   Eq("classic.jump.open.o",e.cur.o,99940);
   Eq("classic.jump.open.c",e.cur.c,99930);
   Eq("classic.jump.volume",e.upd[0].ticks+e.upd[1].ticks+e.upd[2].ticks+e.cur.ticks,3);

   // Reversal up: above the previous brick's open, with the low as its lower wick.
   e.Begin();
   e.Price(99981,t0+20,false);
   e.End(0,0);
   Eq("classic.up.count",e.updCount,1);
   Brick("classic.up",e.upd[0],99960,99980,99930,99980);

   // A jump that reverses from beyond the far edge: no trade inside the body, so it is a gap.
   e.Begin();
   e.Price(99939,t0+30,true);
   e.End(0,0);
   Eq("classic.gapReverse.count",e.updCount,1);
   Brick("classic.gapReverse",e.upd[0],99960,99981,99940,99940);
   Eq("classic.gapReverse.flags",e.upd[0].flags,MR_FLAG_GAP);

   // Resuming from the forming brick and the last closed one gives the same bricks as running on.
   CMeanRenko r;
   r.type=BRICK_CLASSIC;
   r.Setup(20);
   r.Resume(e.cur,99940,99960);
   long prices[]= {99945,99961,99981,99919,99899,99961,99981};
   for(int i=0; i<ArraySize(prices); i++)
     {
      e.Begin();
      r.Begin();
      e.Price(prices[i],t0+40+i,false);
      r.Price(prices[i],t0+40+i,false);
      e.End(0,0);
      r.End(0,0);
      Eq(StringFormat("classic.resume.%d.count",i),r.updCount,e.updCount);
      for(int k=0; k<e.updCount && k<r.updCount; k++)
         Brick(StringFormat("classic.resume.%d.%d",i,k),r.upd[k],e.upd[k].o,e.upd[k].h,e.upd[k].l,e.upd[k].c);
     }
   Eq("classic.resume.total",r.totalClosed,7);

   // Candles follow the same paths as Mean Renko: bullish O-L-H-C.
   e.Setup(20);
   e.Candle(t0+100,100000,100045,99975,100041,0,false);
   Eq("classic.candle.count",e.updCount,3);
   Brick("classic.candle.0",e.upd[0],100000,100000,99980,99980);
   Brick("classic.candle.1",e.upd[1],100000,100020,99975,100020);
   Brick("classic.candle.2",e.upd[2],100020,100040,100020,100040);
  }
//+------------------------------------------------------------------+
