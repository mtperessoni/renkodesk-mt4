//+------------------------------------------------------------------+
//|                                                    TickDelta.mq4 |
//|                                           RenkoDesk, MIT license |
//+------------------------------------------------------------------+
#property copyright   "Copyright 2026, RenkoDesk (MIT license)"
#property version     "1.00"
#property description "Buying minus selling volume per bar, or its running total."
#property description "Renko: from the builder's tick rule (strong colours) or candle estimate (dim)."
#property description "Time charts: estimated from where each M1 candle closed inside its range."
#property strict
#property indicator_separate_window
#property indicator_buffers 5
#property indicator_color1  clrLimeGreen
#property indicator_width1  2
#property indicator_color2  clrRed
#property indicator_width2  2
#property indicator_color3  C'40,90,40'
#property indicator_width3  2
#property indicator_color4  C'110,35,35'
#property indicator_width4  2
#property indicator_color5  clrSilver
#property indicator_width5  2
#property indicator_level1  0
#property indicator_levelcolor clrGray
#property indicator_levelstyle STYLE_DOT

#define MR_FLAG_FLOW_EST 4

enum ENUM_DELTA_DISPLAY
  {
   DELTA_PERCENT=0,    // Delta per bar, % of its volume (-100..100)
   DELTA_TICKS=1,      // Delta per bar, in ticks
   DELTA_CUMULATIVE=2  // Running total of the delta, in ticks
  };

input ENUM_DELTA_DISPLAY Display = DELTA_PERCENT; // What to show

double BuyStrong[];
double SellStrong[];
double BuyDim[];
double SellDim[];
double Cumulative[];
double DeltaTicks[];
double TotalTicks[];

bool g_renko=false;
bool g_buyData=false;
bool g_warned=false;
long g_real[];
int  g_flags[];

int OnInit()
  {
   IndicatorBuffers(7);
   bool bars=(Display!=DELTA_CUMULATIVE);
   SetIndexBuffer(0,BuyStrong);
   SetIndexBuffer(1,SellStrong);
   SetIndexBuffer(2,BuyDim);
   SetIndexBuffer(3,SellDim);
   SetIndexBuffer(4,Cumulative);
   SetIndexBuffer(5,DeltaTicks);
   SetIndexBuffer(6,TotalTicks);
   for(int i=0; i<4; i++)
     {
      SetIndexStyle(i,bars ? DRAW_HISTOGRAM : DRAW_NONE);
      SetIndexLabel(i,(i%2==0) ? "Buying" : "Selling");
     }
   SetIndexStyle(4,bars ? DRAW_NONE : DRAW_LINE);
   SetIndexLabel(4,"Cumulative delta");
   string what=(Display==DELTA_PERCENT) ? "%" : ((Display==DELTA_TICKS) ? "ticks" : "cumulative");
   IndicatorShortName("TickDelta("+what+")");
   IndicatorDigits(Display==DELTA_PERCENT ? 1 : 0);
   return(INIT_SUCCEEDED);
  }

// A candle has no tick directions: a close at its high counts all its volume as buying.
double CandleBuy(const double h,const double l,const double c,const double v)
  {
   if(h>l)
      return(MathRound(v*(c-l)/(h-l)));
   return(MathFloor(v/2));
  }

// Time charts: sums the estimate of every M1 candle inside each bar from `first` on.
// Bars that M1 history no longer reaches stay empty.
void EstimateFromM1(const int first,const int total,const datetime &time[])
  {
   int period=Period();
   MqlRates m1[];
   ArraySetAsSeries(m1,false);
   int got=(period==PERIOD_M1) ? 0 : CopyRates(_Symbol,PERIOD_M1,time[first],TimeCurrent()+60,m1);
   int k=0;
   for(int i=first; i<total; i++)
     {
      DeltaTicks[i]=EMPTY_VALUE;
      TotalTicks[i]=EMPTY_VALUE;
      if(period==PERIOD_M1)
         continue;
      datetime from=time[i];
      datetime to=(i+1<total) ? time[i+1] : from+period*60;
      while(k<got && m1[k].time<from)
         k++;
      double buy=0,vol=0;
      int n=0;
      for(int j=k; j<got && m1[j].time<to; j++,n++)
        {
         buy+=CandleBuy(m1[j].high,m1[j].low,m1[j].close,(double)m1[j].tick_volume);
         vol+=(double)m1[j].tick_volume;
        }
      if(n>0)
        {
         DeltaTicks[i]=2*buy-vol;
         TotalTicks[i]=vol;
        }
     }
  }

int OnCalculate(const int rates_total,
                const int prev_calculated,
                const datetime &time[],
                const double &open[],
                const double &high[],
                const double &low[],
                const double &close[],
                const long &tick_volume[],
                const long &volume[],
                const int &spread[])
  {
   ArraySetAsSeries(time,false);
   ArraySetAsSeries(high,false);
   ArraySetAsSeries(low,false);
   ArraySetAsSeries(close,false);
   ArraySetAsSeries(tick_volume,false);
   ArraySetAsSeries(volume,false);
   ArraySetAsSeries(spread,false);
   ArraySetAsSeries(BuyStrong,false);
   ArraySetAsSeries(SellStrong,false);
   ArraySetAsSeries(BuyDim,false);
   ArraySetAsSeries(SellDim,false);
   ArraySetAsSeries(Cumulative,false);
   ArraySetAsSeries(DeltaTicks,false);
   ArraySetAsSeries(TotalTicks,false);
   if(rates_total<1)
      return(0);

   int first=(prev_calculated>1) ? prev_calculated-1 : 0;
   // Called through iCustom, MT4 passes empty volume[] and spread[] arrays, so both come from the rates.
   if(ArraySize(volume)>=rates_total && ArraySize(spread)>=rates_total)
     {
      ArrayCopy(g_real,volume,0,0,rates_total);
      ArrayCopy(g_flags,spread,0,0,rates_total);
     }
   else
     {
      MqlRates r[];
      ArraySetAsSeries(r,false);
      if(CopyRates(_Symbol,_Period,0,rates_total,r)!=rates_total)
         return(prev_calculated);
      ArrayResize(g_real,rates_total);
      ArrayResize(g_flags,rates_total);
      for(int i=0; i<rates_total; i++)
        {
         g_real[i]=r[i].real_volume;
         g_flags[i]=r[i].spread;
        }
     }
   // Only the builder's renko files carry volume in real_volume; time charts in MT4 have none.
   if(first==0)
     {
      g_renko=false;
      g_buyData=false;
      for(int i=0; i<rates_total && !g_buyData; i++)
        {
         g_renko=g_renko || (g_real[i]>0);
         g_buyData=((g_real[i]>>32)>0);
        }
      // A renko file from before the builder recorded buying volume would read as all selling.
      if(g_renko && !g_buyData && !g_warned)
        {
         Print("TickDelta: this renko file has no buying volume. Update MeanRenkoBuilder so it rebuilds the file.");
         g_warned=true;
        }
     }

   if(g_renko && !g_buyData)
     {
      for(int i=first; i<rates_total; i++)
        {
         DeltaTicks[i]=EMPTY_VALUE;
         TotalTicks[i]=EMPTY_VALUE;
        }
     }
   else if(g_renko)
      for(int i=first; i<rates_total; i++)
        {
         double ticks=(double)(g_real[i] & 0xFFFFFFFF);
         double buy=(double)((g_real[i]>>32) & 0xFFFFFFFF);
         DeltaTicks[i]=2*buy-ticks;
         TotalTicks[i]=ticks;
        }
   else
      if(Period()==PERIOD_M1)
         for(int i=first; i<rates_total; i++)
           {
            double v=(double)tick_volume[i];
            DeltaTicks[i]=2*CandleBuy(high[i],low[i],close[i],v)-v;
            TotalTicks[i]=v;
           }
      else
         EstimateFromM1(first,rates_total,time);

   for(int i=first; i<rates_total; i++)
     {
      BuyStrong[i]=EMPTY_VALUE;
      SellStrong[i]=EMPTY_VALUE;
      BuyDim[i]=EMPTY_VALUE;
      SellDim[i]=EMPTY_VALUE;
      Cumulative[i]=EMPTY_VALUE;
      if(DeltaTicks[i]==EMPTY_VALUE)
         continue;
      double prev=(i>0 && Cumulative[i-1]!=EMPTY_VALUE) ? Cumulative[i-1] : 0;
      Cumulative[i]=prev+DeltaTicks[i];
      double value=(Display==DELTA_PERCENT) ? ((TotalTicks[i]>0) ? 100.0*DeltaTicks[i]/TotalTicks[i] : 0) : DeltaTicks[i];
      bool dim=g_renko && (g_flags[i] & MR_FLAG_FLOW_EST)!=0;
      if(value>=0)
        {
         if(dim)
            BuyDim[i]=value;
         else
            BuyStrong[i]=value;
        }
      else
        {
         if(dim)
            SellDim[i]=value;
         else
            SellStrong[i]=value;
        }
     }
   return(rates_total);
  }
//+------------------------------------------------------------------+
