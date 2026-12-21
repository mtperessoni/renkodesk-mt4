//+------------------------------------------------------------------+
//|                                              MeanRenko/Engine.mqh |
//|                                           RenkoDesk, MIT license |
//| Mean Renko brick engine shared by the builder and its test script.|
//| Prices are integer points, so every level stays on the grid.      |
//+------------------------------------------------------------------+
#property strict

#define MR_FLAG_GAP      1   // the whole body was jumped over: no trade inside it
#define MR_FLAG_COARSE   2   // built from H1/H4/... candles, intrabar order is a guess
#define MR_FLAG_FLOW_EST 4   // buying volume estimated from candles, not from live ticks

enum ENUM_BRICK_TYPE
  {
   BRICK_MEAN=0,    // Mean Renko
   BRICK_CLASSIC=1  // Renko (classic, two-brick reversal)
  };

struct MRBrick
  {
   datetime          time;
   datetime          closeTime;
   long              o;
   long              h;
   long              l;
   long              c;
   long              ticks;
   long              buy;     // part of ticks estimated as buying, the rest as selling
   int               flags;
  };

class CMeanRenko
  {
public:
   ENUM_BRICK_TYPE   type;
   long              brick;
   long              half;
   long              lo;      // classic: bottom and top of the last closed brick
   long              hi;
   bool              has;
   MRBrick           cur;
   datetime          lastTime;
   MRBrick           upd[];
   int               updCount;
   long              totalClosed;
   bool              coarse;

                     CMeanRenko(void) { type=BRICK_MEAN; brick=0; half=0; Reset(); }

   void              Setup(const long brickPoints)
     {
      brick=brickPoints;
      half=brickPoints/2;
      Reset();
     }

   void              Reset(void)
     {
      has=false;
      lo=0;
      hi=0;
      lastTime=0;
      updCount=0;
      totalClosed=0;
      coarse=false;
      ZeroMemory(cur);
      ArrayResize(upd,64);
     }

   // lastLo and lastHi are the last closed brick's bottom and top; only classic Renko uses them.
   void              Resume(const MRBrick &open,const long lastLo=0,const long lastHi=0)
     {
      cur=open;
      has=true;
      lastTime=open.time;
      lo=lastLo;
      hi=lastHi;
     }

   void              Begin(void) { updCount=0; }

   // jump=true when no trade happened between the previous price and this one
   // (a candle open after the previous close, or a live tick).
   void              Price(const long p,const datetime t,const bool jump)
     {
      if(type==BRICK_CLASSIC)
        {
         PriceClassic(p,t,jump);
         return;
        }
      if(!has)
        {
         long m=(long)MathRound((double)p/half)*half;
         Open(m,t);
        }
      bool openedHere=false;
      while(true)
        {
         bool up=(p>cur.o+brick);
         bool down=(p<cur.o-brick);
         if(!up && !down)
           {
            Track(p);
            return;
           }
         long c=up ? cur.o+brick : cur.o-brick;
         Close(c,t,jump && openedHere);
         Open((cur.o+c)/2,t);
         openedHere=true;
        }
     }

   // The update's volume, and its buying part, are shared equally by every brick it touched
   // (the closed ones and the one left open), with the remainder on the open brick.
   void              End(long vol,long buy,const bool estimated=false)
     {
      if(vol<0)
         vol=0;
      if(buy<0)
         buy=0;
      if(buy>vol)
         buy=vol;
      long n=updCount+1;
      long q=vol/n;
      long qb=buy/n;
      for(int i=0; i<updCount; i++)
        {
         upd[i].ticks+=q;
         upd[i].buy+=qb;
         if(estimated)
            upd[i].flags|=MR_FLAG_FLOW_EST;
        }
      cur.ticks+=vol-q*(n-1);
      cur.buy+=buy-qb*(n-1);
      if(estimated && vol>0)
         cur.flags|=MR_FLAG_FLOW_EST;
      if(coarse)
         cur.flags|=MR_FLAG_COARSE;
     }

   // Path inside a candle: bullish or doji O-L-H-C, bearish O-H-L-C.
   // A candle has no tick directions, so its buying volume is estimated from where it closed
   // inside its range: a close at the high counts all of it as buying.
   void              Candle(const datetime t,const long o,const long h,const long l,const long c,const long vol,const bool isCoarse)
     {
      coarse=isCoarse;
      Begin();
      Price(o,t,true);
      if(c>=o)
        {
         Price(l,t,false);
         Price(h,t,false);
        }
      else
        {
         Price(h,t,false);
         Price(l,t,false);
        }
      Price(c,t,false);
      long buy=(h>l) ? (long)MathRound((double)vol*(c-l)/(h-l)) : vol/2;
      End(vol,buy,true);
      coarse=false;
     }

private:
   // A brick opens at the edge of the last one that it extends: its close to continue, its open
   // to reverse. The forming record shows the last close as its open until it knows which.
   void              PriceClassic(const long p,const datetime t,const bool jump)
     {
      if(!has)
        {
         long m=(long)MathRound((double)p/brick)*brick;
         lo=m;
         hi=m;
         Open(m,t);
        }
      bool openedHere=false;
      while(true)
        {
         bool up=(p>hi+brick);
         bool down=(p<lo-brick);
         if(!up && !down)
           {
            Track(p);
            return;
           }
         long o=up ? hi : lo;
         long c=up ? hi+brick : lo-brick;
         // Gap: no trade inside the body. The last price is still on the far side of its open.
         bool gap=jump && (openedHere || (up ? cur.c<=o : cur.c>=o));
         cur.o=o;
         Close(c,t,gap);
         lo=MathMin(o,c);
         hi=MathMax(o,c);
         Open(c,t);
         openedHere=true;
        }
     }

   void              Track(const long p)
     {
      if(p>cur.h) cur.h=p;
      if(p<cur.l) cur.l=p;
      cur.c=p;
     }

   // The close is capped at the level; the wick stays only on the side opposite the close.
   void              Close(const long c,const datetime t,const bool gap)
     {
      if(c>cur.o) cur.h=c; else cur.l=c;
      cur.c=c;
      cur.closeTime=t;
      if(gap)
         cur.flags|=MR_FLAG_GAP;
      if(coarse)
         cur.flags|=MR_FLAG_COARSE;
      if(updCount>=ArraySize(upd))
         ArrayResize(upd,updCount*2);
      upd[updCount++]=cur;
      totalClosed++;
     }

   void              Open(const long o,const datetime t)
     {
      cur.o=o;
      cur.h=o;
      cur.l=o;
      cur.c=o;
      cur.ticks=0;
      cur.buy=0;
      cur.flags=0;
      cur.closeTime=0;
      // Several bricks can complete on one price; each gets its own second so the chart keeps them apart.
      cur.time=(lastTime>0 && t<=lastTime) ? lastTime+1 : t;
      lastTime=cur.time;
      has=true;
     }
  };
//+------------------------------------------------------------------+
