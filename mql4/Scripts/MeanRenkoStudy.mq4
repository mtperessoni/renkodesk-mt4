//+------------------------------------------------------------------+
//|                                               MeanRenkoStudy.mq4 |
//| Short backtest on the renko offline files: how often each reading |
//| (context, flow, direction) points the right way, and the setup in |
//| four layers. Writes MQL4\Files\MeanRenkoStudy*.                  |
//+------------------------------------------------------------------+
#property strict
#property script_show_inputs

input string Symbols        = "EURUSD,GBPCHF,NZDJPY,NZDUSD"; // Symbols with a renko file
input int    RenkoPeriod    = 66;    // Offline period of the renko files
input int    FastEma        = 14;    // Fast EMA
input int    SlowEma        = 21;    // Slow EMA
input int    Horizon        = 5;     // Bricks ahead for the readings
input int    PullbackBricks = 6;     // Bricks back that may hold the pullback
input double StretchedVzo   = 60;    // VZO level counted as stretched
input double CostPips       = 1.0;   // Spread plus commission per trade, in pips
input bool   LiveBricksOnly = false; // Only bricks the builder made from live ticks (exact delta)

#define LAYERS 4
#define MR_FLAG_COARSE   2
#define MR_FLAG_FLOW_EST 4

// A brick built from history only becomes known when the M1 candle that closed it ends: its volume
// and delta are shared out from the whole candle. `known` is that moment and `entry` the price then.
// A brick built from live ticks is known when it closes, at its close.
struct Brick
  {
   datetime          t,known,closeFrom;
   double            o,h,l,c,fast,slow,vfi,vzo,delta,entry;
   int               dir,after;
   bool              live;
  };

struct Stat
  {
   string            name;
   int               n,hits,nNaive,hitsNaive;
   double            sum,sumSq,sumNaive;
  };

struct Book
  {
   int               trades,wins,voided;
   double            gross,net,won,lost,peak,equity,drawdown,r;
  };

#define HOLE_SECONDS (3*86400)

Brick  b[];
int    holes[];
int    estimated[];
int    nb=0;
double pip=0,brickSize=0,drift=0;
int    out=-1,sum=-1;

//+------------------------------------------------------------------+
void Line(const string s) { if(out>=0) FileWriteString(out,s+"\r\n"); }

int Sign(const double v) { return(v>0 ? 1 : (v<0 ? -1 : 0)); }

// TickDelta draws its per-bar value in one of four histogram buffers.
double Delta(const string sym,const int s)
  {
   for(int k=0; k<4; k++)
     {
      double v=iCustom(sym,RenkoPeriod,"TickDelta",k,s);
      if(v!=EMPTY_VALUE)
         return(v);
     }
   return(EMPTY_VALUE);
  }

// Opens the offline chart once the builder has written the file, then waits until its brick count settles.
bool Ready(const string sym)
  {
   bool open=false;
   for(long id=ChartFirst(); id>=0 && !open; id=ChartNext(id))
      open=(ChartSymbol(id)==sym && ChartPeriod(id)==RenkoPeriod);
   for(int i=0; i<300 && !open && !IsStopped(); i++)
     {
      open=(ChartOpen(sym,(ENUM_TIMEFRAMES)RenkoPeriod)>0);
      if(!open)
         Sleep(1000);
     }
   int last=-1,steady=0;
   for(int i=0; i<600 && steady<10 && !IsStopped(); i++)
     {
      int bars=iBars(sym,RenkoPeriod);
      steady=(bars>0 && bars==last) ? steady+1 : 0;
      last=bars;
      Sleep(1000);
     }
   return(steady>=10);
  }

bool Load(const string sym)
  {
   int bars=iBars(sym,RenkoPeriod);
   ArrayResize(b,bars);
   nb=0;
   MqlRates r[];
   ArraySetAsSeries(r,true);
   if(CopyRates(sym,RenkoPeriod,0,bars,r)!=bars)
      return(false);
   for(int s=bars-1; s>=1; s--)
     {
      Brick x;
      x.t=iTime(sym,RenkoPeriod,s);
      x.o=iOpen(sym,RenkoPeriod,s);
      x.h=iHigh(sym,RenkoPeriod,s);
      x.l=iLow(sym,RenkoPeriod,s);
      x.c=iClose(sym,RenkoPeriod,s);
      x.fast=iMA(sym,RenkoPeriod,FastEma,0,MODE_EMA,PRICE_CLOSE,s);
      x.slow=iMA(sym,RenkoPeriod,SlowEma,0,MODE_EMA,PRICE_CLOSE,s);
      x.vfi=iCustom(sym,RenkoPeriod,"VolumeFlow",0,s);
      x.vzo=iCustom(sym,RenkoPeriod,"VolumeZone",0,s);
      x.delta=Delta(sym,s);
      x.dir=(x.c>x.o) ? 1 : -1;
      // The next brick opens on the update that closed this one (one second apart when several close at once).
      datetime closed=iTime(sym,RenkoPeriod,s-1);
      x.live=((r[s].spread & (MR_FLAG_COARSE|MR_FLAG_FLOW_EST))==0);
      if(x.live)
        {
         x.known=closed;
         x.closeFrom=closed;
         x.entry=x.c;
        }
      else
        {
         x.known=closed-closed%60+60;
         x.closeFrom=x.known-60;
         int m1=iBarShift(sym,PERIOD_M1,x.closeFrom,true);
         x.entry=(m1>=0) ? iClose(sym,PERIOD_M1,m1) : 0;
        }
      x.after=-1;
      if(x.vfi==EMPTY_VALUE || x.vzo==EMPTY_VALUE || x.delta==EMPTY_VALUE || x.entry==0)
         continue;
      b[nb++]=x;
     }
   ArrayResize(b,nb);
   // Running count of history holes (longer than a weekend) up to each brick.
   ArrayResize(holes,nb);
   ArrayResize(estimated,nb);
   for(int i=0; i<nb; i++)
     {
      estimated[i]=((i>0) ? estimated[i-1] : 0)+(b[i].live ? 0 : 1);
      holes[i]=(i>0) ? holes[i-1]+((b[i].known-b[i-1].known>HOLE_SECONDS) ? 1 : 0) : 0;
      if(i>0 && holes[i]!=holes[i-1])
         Line(StringFormat("History hole from %s to %s: readings across it are left out",TimeToString(b[i-1].known),TimeToString(b[i].known)));
     }
   Line(StringFormat("Bricks from live ticks: %d of %d",nb-estimated[nb-1],nb));
   // `after` is the first brick that cannot have closed before the reading was known.
   int k=1;
   for(int i=0; i<nb; i++)
     {
      if(k<=i)
         k=i+1;
      while(k<nb && b[k].closeFrom<b[i].known)
         k++;
      b[i].after=(k<nb) ? k : -1;
     }
   int digits=(int)MarketInfo(sym,MODE_DIGITS);
   double point=MarketInfo(sym,MODE_POINT);
   pip=(digits==3 || digits==5) ? point*10 : point;
   brickSize=(nb>0) ? MathAbs(b[0].c-b[0].o) : 0;
   // The entry price lies inside the brick still forming at that moment. When it does not, the candle
   // was a bad tick (dozens of bricks in one minute) or the bricks' one-second offsets crossed into the
   // next minute, and the reading is dropped.
   int dropped=0;
   for(int i=0; i<nb; i++)
      if(b[i].after>=0 && MathAbs(b[i].entry-b[b[i].after].o)>brickSize+point/2)
        {
         b[i].after=-1;
         dropped++;
        }
   Line(StringFormat("Readings dropped for inconsistent data: %d",dropped));
   return(nb>FastEma+SlowEma+Horizon+PullbackBricks);
  }

//+------------------------------------------------------------------+
//| Readings                                                          |
//+------------------------------------------------------------------+
bool Hole(const int from,const int to) { return(holes[to]!=holes[MathMax(from,0)]); }

// Bricks from..to can be measured: no history hole and, when asked, all built from live ticks.
bool Usable(const int from,const int to)
  {
   if(Hole(from,to))
      return(false);
   return(!LiveBricksOnly || (b[from].live && estimated[to]==estimated[from]));
  }

// After a hole the indicators still carry the old segment; VFI needs twice its length to forget it.
bool Settled(const int i) { return(!Hole(i-2*130,i)); }

// Tradable: from the price when the reading is known to the close of the Horizon-th brick after it.
double Forward(const int i)
  {
   int k=b[i].after;
   if(k<0 || k+Horizon-1>=nb || !Usable(i,k+Horizon-1))
      return(EMPTY_VALUE);
   return((b[k+Horizon-1].c-b[i].entry)/pip);
  }

void Add(Stat &st,const int i,const int predicted)
  {
   if(predicted==0 || !Settled(i))
      return;
   double fwd=Forward(i);
   if(fwd!=EMPTY_VALUE && fwd!=0)
     {
      double x=predicted*(fwd-drift);
      st.n++;
      st.sum+=x;
      st.sumSq+=x*x;
      if(predicted*fwd>0)
         st.hits++;
     }
   // Naive: from the brick's own close, as if its volume were known then. Kept to show the leak.
   if(i+Horizon<nb && b[i+Horizon].c!=b[i].c && Usable(i,i+Horizon))
     {
      st.nNaive++;
      st.sumNaive+=predicted*(b[i+Horizon].c-b[i].c)/pip;
      if(predicted*(b[i+Horizon].c-b[i].c)>0)
         st.hitsNaive++;
     }
  }

void Readings(const string sym)
  {
   int all=0,ups=0;
   double total=0;
   for(int i=0; i<nb; i++)
     {
      double fwd=Forward(i);
      if(fwd==EMPTY_VALUE || fwd==0 || !Settled(i))
         continue;
      all++;
      total+=fwd;
      if(fwd>0)
         ups++;
     }
   drift=(all>0) ? total/all : 0;
   Line(StringFormat("Bricks %d of %.1f pips. %d bricks after a reading, price was higher in %.1f%% of cases (drift %.2f pips)",
                     nb,brickSize/pip,Horizon,(all>0) ? 100.0*ups/all : 0,drift));

   string names[]=
     {
      "Direction  last brick continues",
      "Context    EMA14 vs EMA21",
      "Context    VFI side of zero",
      "Context    EMAs and VFI agree",
      "Flow       delta sign of the brick",
      "Flow       VZO rising/falling",
      "Flow       brick against its delta (absorption)",
      "Zone       VZO > +40 sell / < -40 buy",
      "Zone       VZO back from extreme with the EMAs"
     };
   int count=ArraySize(names);
   Stat st[];
   ArrayResize(st,count);
   for(int k=0; k<count; k++)
     {
      ZeroMemory(st[k]);
      st[k].name=names[k];
     }
   for(int i=1; i<nb; i++)
     {
      int ema=Sign(b[i].fast-b[i].slow);
      int vfi=Sign(b[i].vfi);
      Add(st[0],i,b[i].dir);
      Add(st[1],i,ema);
      Add(st[2],i,vfi);
      Add(st[3],i,(ema==vfi) ? ema : 0);
      Add(st[4],i,Sign(b[i].delta));
      Add(st[5],i,Sign(b[i].vzo-b[i-1].vzo));
      Add(st[6],i,(Sign(b[i].delta)==-b[i].dir) ? -b[i].dir : 0);
      Add(st[7],i,(b[i].vzo>40) ? -1 : ((b[i].vzo<-40) ? 1 : 0));
      int back=0;
      if(ema>0 && b[i-1].vzo<-40 && b[i].vzo>=-40)
         back=1;
      if(ema<0 && b[i-1].vzo>40 && b[i].vzo<=40)
         back=-1;
      Add(st[8],i,back);
     }
   Line(StringFormat("%-50s %7s %7s %9s %7s | %8s %10s","Reading","n","hit %","pips/sig","t","naive %","naive pips"));
   for(int k=0; k<count; k++)
     {
      if(st[k].n<2)
        {
         Line(StringFormat("%-50s %7d","  "+st[k].name,st[k].n));
         continue;
        }
      double mean=st[k].sum/st[k].n;
      double sd=MathSqrt(MathMax(0,(st[k].sumSq-st[k].n*mean*mean)/(st[k].n-1)));
      // Readings Horizon bricks long overlap, so the plain t-statistic is divided by sqrt(Horizon).
      double t=(sd>0) ? mean/sd*MathSqrt(st[k].n)/MathSqrt(Horizon) : 0;
      Line(StringFormat("%-50s %7d %7.1f %9.2f %7.2f | %8.1f %10.2f","  "+st[k].name,st[k].n,100.0*st[k].hits/st[k].n,mean,t,
                        (st[k].nNaive>0) ? 100.0*st[k].hitsNaive/st[k].nNaive : 0,(st[k].nNaive>0) ? st[k].sumNaive/st[k].nNaive : 0));
      FileWriteString(sum,StringFormat("%s,%d,reading,%s,%d,%d,%.6f,%.6f\r\n",sym,RenkoPeriod,st[k].name,st[k].n,st[k].hits,mean,t));
     }
  }

//+------------------------------------------------------------------+
//| Setup in layers                                                   |
//+------------------------------------------------------------------+
bool Setup(const int layer,const int i,const int d)
  {
   if(i<PullbackBricks+1)
      return(false);
   bool context=(d*(b[i].fast-b[i].slow)>0 && d*(b[i].c-b[i].slow)>0);
   bool trigger=(b[i].dir==d && b[i-1].dir==-d);
   bool pullback=false;
   for(int j=i-PullbackBricks; j<i && !pullback; j++)
      pullback=(b[j].dir==-d && d*(b[j].c-b[j].fast)<=0);
   if(!(context && trigger && pullback))
      return(false);
   if(layer>=1 && d*b[i].vfi<=0)
      return(false);
   if(layer>=2 && !(d*(b[i].vzo-b[i-1].vzo)>0 && d*b[i].vzo<StretchedVzo))
      return(false);
   if(layer>=3 && d*b[i].delta<=0)
      return(false);
   return(true);
  }

void Close(Book &bk,const double gross,const double risk,const string sym,const int layer,const int i0,const int i1,const int d,const double exitPx,const int h)
  {
   double net=gross-CostPips;
   bk.trades++;
   bk.gross+=gross;
   bk.net+=net;
   if(net>0)
     {
      bk.wins++;
      bk.won+=net;
     }
   else
      bk.lost-=net;
   bk.r+=(risk>0) ? net/risk : 0;
   bk.equity+=net;
   if(bk.equity>bk.peak)
      bk.peak=bk.equity;
   if(bk.peak-bk.equity>bk.drawdown)
      bk.drawdown=bk.peak-bk.equity;
   FileWriteString(h,StringFormat("%s,%d,%d,%d,%d,%d,%.5f,%.5f,%.2f,%.2f\r\n",sym,RenkoPeriod,layer,(long)b[i0].known,(long)b[i1].known,
                                  d,b[i0].entry,exitPx,gross,risk));
  }

// One position at a time. The signal brick is known when its M1 candle ends and the trade enters at
// that candle's close. Stop beyond the pullback, at least one brick away; exit at the close of the
// first brick beyond the slow EMA, or at the stop.
void Trades(const string sym,const int h)
  {
   string names[LAYERS]= {"EMAs + pullback + resumption brick","+ VFI on the trade side","+ VZO turning, not stretched","+ delta with the trade"};
   Line(StringFormat("%-40s %7s %7s %9s %9s %9s %7s %8s %7s %7s","Setup layer","trades","win %","gross/tr","net/tr","net pips","PF","max DD","avg R","voided"));
   for(int layer=0; layer<LAYERS; layer++)
     {
      Book bk;
      ZeroMemory(bk);
      int i=1;
      while(i<nb)
        {
         int d=0;
         for(int dd=1; dd>=-1 && d==0; dd-=2)
            if(Setup(layer,i,dd))
               d=dd;
         if(d==0 || b[i].after<0 || !Settled(i) || !Usable(i,i))
           {
            i++;
            continue;
           }
         double entry=b[i].entry;
         double extreme=entry;
         for(int j=i-PullbackBricks; j<=i; j++)
            extreme=(d>0) ? MathMin(extreme,b[j].l) : MathMax(extreme,b[j].h);
         double stop=(d*(entry-extreme)<brickSize) ? entry-d*brickSize : extreme;
         double risk=MathAbs(entry-stop)/pip+CostPips;
         int m=b[i].after;
         for(; m<nb; m++)
           {
            // A trade still open when history breaks off, or leaves the live bricks, has no exit price.
            if(!Usable(i,m))
              {
               bk.voided++;
               break;
              }
            if((d>0) ? (b[m].l<=stop) : (b[m].h>=stop))
              {
               Close(bk,d*(stop-entry)/pip,risk,sym,layer,i,m,d,stop,h);
               break;
              }
            if(d*(b[m].c-b[m].slow)<0)
              {
               Close(bk,d*(b[m].c-entry)/pip,risk,sym,layer,i,m,d,b[m].c,h);
               break;
              }
           }
         i=m+1;
        }
      double pf=(bk.lost>0) ? bk.won/bk.lost : 0;
      int n=MathMax(bk.trades,1);
      Line(StringFormat("%-40s %7d %7.1f %9.2f %9.2f %9.1f %7.2f %8.1f %7.2f %7d",names[layer],bk.trades,100.0*bk.wins/n,bk.gross/n,
                        bk.net/n,bk.net,pf,bk.drawdown,bk.r/n,bk.voided));
      FileWriteString(sum,StringFormat("%s,%d,setup,%s,%d,%d,%.6f,%.6f\r\n",sym,RenkoPeriod,names[layer],bk.trades,bk.wins,bk.gross,bk.net));
     }
  }

// Per-brick inputs, for checking the study outside the terminal.
void Features(const string sym)
  {
   int h=FileOpen(StringFormat("MeanRenkoStudy_%s_%d_bricks.csv",sym,RenkoPeriod),FILE_WRITE|FILE_TXT|FILE_ANSI);
   if(h<0)
      return;
   FileWriteString(h,StringFormat("# pip=%.10f brick=%.10f cost=%.6f horizon=%d pullback=%d stretched=%.2f\r\n",pip,brickSize,CostPips,Horizon,PullbackBricks,StretchedVzo));
   FileWriteString(h,"time,known,open,high,low,close,entry,after,fast,slow,vfi,vzo,delta\r\n");
   for(int i=0; i<nb; i++)
      FileWriteString(h,StringFormat("%d,%d,%.5f,%.5f,%.5f,%.5f,%.5f,%d,%.10f,%.10f,%.10f,%.10f,%.10f\r\n",(long)b[i].t,(long)b[i].known,
                                     b[i].o,b[i].h,b[i].l,b[i].c,b[i].entry,b[i].after,b[i].fast,b[i].slow,b[i].vfi,b[i].vzo,b[i].delta));
   FileClose(h);
  }

void OnStart()
  {
   out=FileOpen("MeanRenkoStudy.txt",FILE_WRITE|FILE_TXT|FILE_ANSI);
   sum=FileOpen("MeanRenkoStudy_summary.csv",FILE_WRITE|FILE_TXT|FILE_ANSI);
   int trades=FileOpen("MeanRenkoStudy_trades.csv",FILE_WRITE|FILE_TXT|FILE_ANSI);
   FileWriteString(sum,"symbol,period,kind,name,n,hits,a,b\r\n");
   FileWriteString(trades,"symbol,period,layer,entry_known,exit_known,dir,entry,exit,gross_pips,risk_pips\r\n");
   Line(StringFormat("MeanRenkoStudy: EMA %d/%d, horizon %d bricks, pullback %d bricks, cost %.2f pips per trade%s",FastEma,SlowEma,Horizon,PullbackBricks,CostPips,
                     LiveBricksOnly ? ", live bricks only" : ""));
   string list[];
   int count=StringSplit(Symbols,',',list);
   for(int k=0; k<count; k++)
     {
      string sym=list[k];
      StringTrimLeft(sym);
      StringTrimRight(sym);
      Line("");
      Line(StringFormat("==== %s M%d ====",sym,RenkoPeriod));
      if(!Ready(sym))
        {
         Line("no renko file: run MeanRenkoBuilder on this symbol with the same offline period");
         continue;
        }
      if(!Load(sym))
        {
         Line("not enough bricks with every indicator");
         continue;
        }
      Line(StringFormat("From %s to %s",TimeToString(b[0].t),TimeToString(b[nb-1].t)));
      Features(sym);
      Readings(sym);
      Line("");
      Trades(sym,trades);
     }
   Line("");
   Line("END");
   FileClose(trades);
   FileClose(sum);
   FileClose(out);
   Print("MeanRenkoStudy: done.");
  }
//+------------------------------------------------------------------+
