//+------------------------------------------------------------------+
//|                                                   VolumeFlow.mq4 |
//|                                           RenkoDesk, MIT license |
//+------------------------------------------------------------------+
#property copyright   "Copyright 2026, RenkoDesk (MIT license)"
#property version     "1.00"
#property description "Volume Flow Indicator (Katsanos, 2004) with the defaults of LazyBear's version."
#property description "Works on time charts and on renko offline charts."
#property strict
#property indicator_separate_window
#property indicator_buffers 4
#property indicator_color1  clrDodgerBlue
#property indicator_width1  2
#property indicator_color2  clrOrange
#property indicator_color3  clrSeaGreen
#property indicator_width3  2
#property indicator_color4  clrFireBrick
#property indicator_width4  2
#property indicator_level1  0
#property indicator_levelcolor clrGray
#property indicator_levelstyle STYLE_DOT

input int    VfiLength        = 130;   // VFI length (bars)
input double Coef             = 0.2;   // Price cutoff, as a share of volatility
input double VolumeCutoff     = 2.5;   // Volume cap, as a multiple of average volume
input int    VolatilityLength = 30;    // Bars for the volatility behind the cutoff
input int    SignalLength     = 5;     // Signal EMA length
input bool   Smooth           = false; // Smooth VFI with a 3-bar SMA
input bool   ShowHistogram    = true;  // Histogram of VFI minus signal

double Vfi[];
double Signal[];
double HistUp[];
double HistDn[];
double RawVfi[];
double Flow[];
double LogChange[];

//+------------------------------------------------------------------+
int OnInit()
  {
   if(VfiLength<2 || VolatilityLength<2 || SignalLength<1 || Coef<0 || VolumeCutoff<=0)
     {
      Alert("VolumeFlow: lengths must be at least 2 (signal at least 1) and the cutoffs positive.");
      return(INIT_PARAMETERS_INCORRECT);
     }
   IndicatorBuffers(7);
   SetIndexBuffer(0,Vfi);
   SetIndexStyle(0,DRAW_LINE);
   SetIndexLabel(0,"VFI");
   SetIndexBuffer(1,Signal);
   SetIndexStyle(1,DRAW_LINE);
   SetIndexLabel(1,"Signal");
   SetIndexBuffer(2,HistUp);
   SetIndexStyle(2,ShowHistogram ? DRAW_HISTOGRAM : DRAW_NONE);
   SetIndexLabel(2,"VFI - signal");
   SetIndexBuffer(3,HistDn);
   SetIndexStyle(3,ShowHistogram ? DRAW_HISTOGRAM : DRAW_NONE);
   SetIndexLabel(3,"VFI - signal");
   SetIndexBuffer(4,RawVfi);
   SetIndexBuffer(5,Flow);
   SetIndexBuffer(6,LogChange);
   IndicatorShortName(StringFormat("VolumeFlow(%d, %.2f, %.1f, %d)",VfiLength,Coef,VolumeCutoff,SignalLength));
   IndicatorDigits(4);
   return(INIT_SUCCEEDED);
  }

//+------------------------------------------------------------------+
double Typical(const double &high[],const double &low[],const double &close[],const int i)
  {
   return((high[i]+low[i]+close[i])/3.0);
  }

// Average volume of the VfiLength bars before i, as `sma(volume, length)[1]` in the original.
double AverageVolume(const long &volume[],const int i)
  {
   double sum=0;
   for(int k=i-VfiLength; k<i; k++)
      sum+=(double)volume[k];
   return(sum/VfiLength);
  }

// Population standard deviation, as Pine's stdev.
double Volatility(const int i)
  {
   double mean=0;
   for(int k=i-VolatilityLength+1; k<=i; k++)
      mean+=LogChange[k];
   mean/=VolatilityLength;
   double var=0;
   for(int k=i-VolatilityLength+1; k<=i; k++)
      var+=(LogChange[k]-mean)*(LogChange[k]-mean);
   return(MathSqrt(var/VolatilityLength));
  }

void Compute(const int i,const double &high[],const double &low[],const double &close[],const long &volume[])
  {
   Vfi[i]=EMPTY_VALUE;
   Signal[i]=EMPTY_VALUE;
   HistUp[i]=EMPTY_VALUE;
   HistDn[i]=EMPTY_VALUE;
   RawVfi[i]=EMPTY_VALUE;
   Flow[i]=EMPTY_VALUE;
   LogChange[i]=EMPTY_VALUE;
   if(i<1)
      return;

   double tp=Typical(high,low,close,i);
   double prev=Typical(high,low,close,i-1);
   LogChange[i]=(tp>0 && prev>0) ? MathLog(tp)-MathLog(prev) : 0;

   int firstFlow=MathMax(VolatilityLength,VfiLength);
   if(i<firstFlow)
      return;
   double vave=AverageVolume(volume,i);
   double cutoff=Coef*Volatility(i)*close[i];
   double vc=MathMin((double)volume[i],vave*VolumeCutoff);
   double mf=tp-prev;
   Flow[i]=(mf>cutoff) ? vc : ((mf<-cutoff) ? -vc : 0);

   if(i<firstFlow+VfiLength-1 || vave<=0)
      return;
   double sum=0;
   for(int k=i-VfiLength+1; k<=i; k++)
      sum+=Flow[k];
   RawVfi[i]=sum/vave;

   if(!Smooth)
      Vfi[i]=RawVfi[i];
   else
      if(RawVfi[i-1]!=EMPTY_VALUE && RawVfi[i-2]!=EMPTY_VALUE)
         Vfi[i]=(RawVfi[i]+RawVfi[i-1]+RawVfi[i-2])/3.0;
   if(Vfi[i]==EMPTY_VALUE)
      return;

   double alpha=2.0/(SignalLength+1);
   Signal[i]=(Signal[i-1]!=EMPTY_VALUE) ? alpha*Vfi[i]+(1-alpha)*Signal[i-1] : Vfi[i];
   double d=Vfi[i]-Signal[i];
   if(d>=0)
      HistUp[i]=d;
   else
      HistDn[i]=d;
  }

//+------------------------------------------------------------------+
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
   ArraySetAsSeries(high,false);
   ArraySetAsSeries(low,false);
   ArraySetAsSeries(close,false);
   ArraySetAsSeries(tick_volume,false);
   ArraySetAsSeries(Vfi,false);
   ArraySetAsSeries(Signal,false);
   ArraySetAsSeries(HistUp,false);
   ArraySetAsSeries(HistDn,false);
   ArraySetAsSeries(RawVfi,false);
   ArraySetAsSeries(Flow,false);
   ArraySetAsSeries(LogChange,false);

   int first=(prev_calculated>1) ? prev_calculated-1 : 0;
   for(int i=first; i<rates_total; i++)
      Compute(i,high,low,close,tick_volume);
   return(rates_total);
  }
//+------------------------------------------------------------------+
