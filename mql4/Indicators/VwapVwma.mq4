//+------------------------------------------------------------------+
//|                                                      VwapVwma.mq4 |
//|                                           RenkoDesk, MIT license |
//+------------------------------------------------------------------+
#property copyright   "Copyright 2026, RenkoDesk (MIT license)"
#property version     "1.00"
#property description "VWAP (daily, weekly, monthly or rolling, with optional deviation bands) and two VWMAs"
#property description "on the price chart. Volume is the chart's tick volume. For time and renko charts."
#property strict
#property indicator_chart_window
#property indicator_buffers 5

#include <Trend/Common.mqh>

input bool               ShowVwap       = true;          // Draw the VWAP
input VwapAnchor         VwapAnchorBy   = ANCHOR_DAILY;  // VWAP anchor
input int                ResetHour      = 0;             // Server hour a daily, weekly or monthly VWAP restarts
input int                VwapBars       = 100;           // Bars of the rolling VWAP
input ENUM_APPLIED_PRICE VwapPrice      = PRICE_TYPICAL; // Price the VWAP averages
input color              VwapColor      = clrDodgerBlue; // VWAP colour
input int                VwapWidth      = 3;             // VWAP width (1 when the style is not solid)
input ENUM_LINE_STYLE    VwapStyle      = STYLE_SOLID;   // VWAP style
input bool               ShowBands      = false;         // Draw VWAP plus and minus a standard deviation
input double             BandMultiplier = 1.0;           // Standard deviations of the bands
input color              BandColor      = clrSteelBlue;  // Band colour
input bool               ShowVwma1      = true;          // Draw the first VWMA
input int                Vwma1Length    = 21;            // First VWMA length
input color              Vwma1Color     = clrSilver;     // First VWMA colour
input int                Vwma1Width     = 2;             // First VWMA width
input bool               ShowVwma2      = true;          // Draw the second VWMA
input int                Vwma2Length    = 50;            // Second VWMA length
input color              Vwma2Color     = clrKhaki;      // Second VWMA colour
input int                Vwma2Width     = 2;             // Second VWMA width
input ENUM_APPLIED_PRICE VwmaPrice      = PRICE_CLOSE;   // Price the VWMAs average

double Vwap[];       // 0
double BandUp[];     // 1
double BandDn[];     // 2
double Vwma1[];      // 3
double Vwma2[];      // 4
double SessVol[];    // 5 running volume of the current VWAP period
double SessPriceVol[]; // 6 running price x volume
double SessPriceSq[];  // 7 running price squared x volume

//+------------------------------------------------------------------+
int OnInit()
  {
   if(VwapBars<2 || Vwma1Length<2 || Vwma2Length<2 || BandMultiplier<=0 || ResetHour<0 || ResetHour>23 ||
      VwapWidth<1 || Vwma1Width<1 || Vwma2Width<1)
     {
      Alert("VwapVwma: VWAP bars and VWMA lengths must be at least 2, widths at least 1, the band multiple above 0 and the reset hour 0 to 23.");
      return(INIT_PARAMETERS_INCORRECT);
     }
   IndicatorBuffers(8);
   SetIndexBuffer(0,Vwap);
   SetIndexStyle(0,ShowVwap ? DRAW_LINE : DRAW_NONE,VwapStyle,VwapWidth,VwapColor);
   SetIndexBuffer(1,BandUp);
   SetIndexStyle(1,(ShowVwap && ShowBands) ? DRAW_LINE : DRAW_NONE,STYLE_DOT,1,BandColor);
   SetIndexBuffer(2,BandDn);
   SetIndexStyle(2,(ShowVwap && ShowBands) ? DRAW_LINE : DRAW_NONE,STYLE_DOT,1,BandColor);
   SetIndexBuffer(3,Vwma1);
   SetIndexStyle(3,ShowVwma1 ? DRAW_LINE : DRAW_NONE,STYLE_SOLID,Vwma1Width,Vwma1Color);
   SetIndexBuffer(4,Vwma2);
   SetIndexStyle(4,ShowVwma2 ? DRAW_LINE : DRAW_NONE,STYLE_SOLID,Vwma2Width,Vwma2Color);
   SetIndexBuffer(5,SessVol);
   SetIndexBuffer(6,SessPriceVol);
   SetIndexBuffer(7,SessPriceSq);
   SetIndexLabel(0,(VwapAnchorBy==ANCHOR_ROLLING) ? StringFormat("VWAP (%d bars)",VwapBars) : "VWAP");
   SetIndexLabel(1,"VWAP upper");
   SetIndexLabel(2,"VWAP lower");
   SetIndexLabel(3,StringFormat("VWMA %d",Vwma1Length));
   SetIndexLabel(4,StringFormat("VWMA %d",Vwma2Length));
   for(int k=5; k<8; k++)
      SetIndexLabel(k,NULL);
   IndicatorShortName("VwapVwma");
   return(INIT_SUCCEEDED);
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
   if(rates_total<2)
      return(0);
   ArraySetAsSeries(time,false);
   ArraySetAsSeries(open,false);
   ArraySetAsSeries(high,false);
   ArraySetAsSeries(low,false);
   ArraySetAsSeries(close,false);
   ArraySetAsSeries(tick_volume,false);
   ArraySetAsSeries(Vwap,false);   ArraySetAsSeries(BandUp,false);  ArraySetAsSeries(BandDn,false);
   ArraySetAsSeries(Vwma1,false);  ArraySetAsSeries(Vwma2,false);
   ArraySetAsSeries(SessVol,false); ArraySetAsSeries(SessPriceVol,false); ArraySetAsSeries(SessPriceSq,false);

   int first=(prev_calculated>1) ? prev_calculated-1 : 0;
   for(int i=first; i<rates_total; i++)
     {
      double vwap=0,sd=0;
      bool   ok;
      if(VwapAnchorBy==ANCHOR_ROLLING)
         ok=TcVwapWindow(i,VwapBars,VwapPrice,open,high,low,close,tick_volume,vwap,sd);
      else
        {
         bool restart=(i==0) || TcPeriodKey(time[i],VwapAnchorBy,ResetHour)!=TcPeriodKey(time[i-1],VwapAnchorBy,ResetHour);
         double price=TcPrice(VwapPrice,open[i],high[i],low[i],close[i]);
         ok=TcVwapSession(i,restart,price,(double)tick_volume[i],SessVol,SessPriceVol,SessPriceSq,vwap,sd);
         // The first bar of a period is left empty so the line breaks between periods.
         if(restart)
            ok=false;
        }
      Vwap[i]=ok ? vwap : EMPTY_VALUE;
      BandUp[i]=ok ? vwap+BandMultiplier*sd : EMPTY_VALUE;
      BandDn[i]=ok ? vwap-BandMultiplier*sd : EMPTY_VALUE;
      Vwma1[i]=TcVwma(i,Vwma1Length,VwmaPrice,open,high,low,close,tick_volume);
      Vwma2[i]=TcVwma(i,Vwma2Length,VwmaPrice,open,high,low,close,tick_volume);
     }
   return(rates_total);
  }
//+------------------------------------------------------------------+
