//+------------------------------------------------------------------+
//|                                                   VolumeZone.mq4 |
//|                                           RenkoDesk, MIT license |
//+------------------------------------------------------------------+
#property copyright   "Copyright 2026, RenkoDesk (MIT license)"
#property version     "1.00"
#property description "Volume Zone Oscillator (Walid Khalil, 2009): the share of volume on rising bars,"
#property description "from -100 to +100, with overbought and oversold zones. For time and renko charts."
#property strict
#property indicator_separate_window
#property indicator_buffers 1
#property indicator_color1  clrGold
#property indicator_width1  2
#property indicator_minimum -100
#property indicator_maximum 100
#property indicator_level1  60
#property indicator_level2  40
#property indicator_level3  5
#property indicator_level4  -5
#property indicator_level5  -40
#property indicator_level6  -60
#property indicator_levelcolor clrDimGray
#property indicator_levelstyle STYLE_DOT

input int VzoLength = 14; // EMA length

double Vzo[];
double SignedEma[];
double VolumeEma[];

int OnInit()
  {
   if(VzoLength<1)
     {
      Alert("VolumeZone: VzoLength must be at least 1.");
      return(INIT_PARAMETERS_INCORRECT);
     }
   IndicatorBuffers(3);
   SetIndexBuffer(0,Vzo);
   SetIndexStyle(0,DRAW_LINE);
   SetIndexLabel(0,"VZO");
   SetIndexBuffer(1,SignedEma);
   SetIndexBuffer(2,VolumeEma);
   IndicatorShortName(StringFormat("VolumeZone(%d)",VzoLength));
   IndicatorDigits(1);
   return(INIT_SUCCEEDED);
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
   ArraySetAsSeries(close,false);
   ArraySetAsSeries(tick_volume,false);
   ArraySetAsSeries(Vzo,false);
   ArraySetAsSeries(SignedEma,false);
   ArraySetAsSeries(VolumeEma,false);

   double alpha=2.0/(VzoLength+1);
   int first=(prev_calculated>1) ? prev_calculated-1 : 0;
   for(int i=first; i<rates_total; i++)
     {
      Vzo[i]=EMPTY_VALUE;
      SignedEma[i]=EMPTY_VALUE;
      VolumeEma[i]=EMPTY_VALUE;
      if(i<1)
         continue;
      double v=(double)tick_volume[i];
      double signedVol=(close[i]>close[i-1]) ? v : ((close[i]<close[i-1]) ? -v : 0);
      if(SignedEma[i-1]==EMPTY_VALUE)
        {
         SignedEma[i]=signedVol;
         VolumeEma[i]=v;
        }
      else
        {
         SignedEma[i]=alpha*signedVol+(1-alpha)*SignedEma[i-1];
         VolumeEma[i]=alpha*v+(1-alpha)*VolumeEma[i-1];
        }
      // The EMAs start from one bar, so the first values swing widely until they settle.
      if(i>=VzoLength && VolumeEma[i]>0)
         Vzo[i]=100.0*SignedEma[i]/VolumeEma[i];
     }
   return(rates_total);
  }
//+------------------------------------------------------------------+
