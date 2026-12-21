//+------------------------------------------------------------------+
//|                                                    TrendHisto.mq4 |
//|                                           RenkoDesk, MIT license |
//+------------------------------------------------------------------+
#property copyright   "Copyright 2026, RenkoDesk (MIT license)"
#property version     "1.00"
#property description "MACD-style histogram of EMA 14 minus EMA 21 in bricks, the EMA 21 minus EMA 100 line,"
#property description "buy and sell dots and a trend label. For time and renko charts. Pair it with TrendMA."
#property strict
#property indicator_separate_window
#property indicator_buffers 7
#property indicator_level1 0
#property indicator_levelcolor clrGray
#property indicator_levelstyle STYLE_DOT

#include <Trend/Common.mqh>

input int    FastLength   = 14;    // Fast EMA length
input int    SlowLength   = 21;    // Slow EMA length
input int    MidLength    = 100;   // Mid EMA length
input int    LongLength   = 200;   // Long EMA length
input int    BrickPoints  = 0;     // Brick size in points, 0 = mean body of the last UnitBars bars
input int    UnitBars     = 100;   // Bars of the automatic brick size
input double MinHist      = 0.2;   // Smallest histogram height (bricks) that makes a pullback signal
input double MaxExtension = 6.0;   // No signal when the close is farther than this many bricks from the slow EMA
input bool   Require200   = true;  // A buy needs the mid EMA above the long EMA (a sell, the opposite)
input bool   UseVolume    = false; // The signal bar's volume must exceed its average
input int    VolumeBars   = 20;    // Bars of that average volume
input bool   AlertPopup   = true;  // Popup alert on a new signal
input bool   AlertPush    = false; // Push notification on a new signal

double UpGrow[];   // 0 histogram above zero, growing
double UpFade[];   // 1 histogram above zero, shrinking
double DnGrow[];   // 2 histogram below zero, growing
double DnFade[];   // 3 histogram below zero, shrinking
double Macro[];    // 4 (slow EMA - mid EMA) in bricks
double BuyDot[];   // 5
double SellDot[];  // 6
double Raw[];      // 7 EMA fast - EMA slow, in bricks
double State[];    // 8 -2..+2
double EmaF[];     // 9
double EmaS[];     // 10
double EmaM[];     // 11
double EmaL[];     // 12

string   Name = "TrendHisto";
string   LabelName = "TrendHisto_label";
datetime LastAlert = 0;

//+------------------------------------------------------------------+
int OnInit()
  {
   if(FastLength<1 || SlowLength<1 || MidLength<1 || LongLength<1 || BrickPoints<0 || UnitBars<1 ||
      MinHist<0 || MaxExtension<=0 || VolumeBars<1)
     {
      Alert("TrendHisto: lengths and bar counts must be positive, the brick size and the minimum height not negative, the extension above 0.");
      return(INIT_PARAMETERS_INCORRECT);
     }
   IndicatorBuffers(13);
   SetIndexBuffer(0,UpGrow);  SetIndexStyle(0,DRAW_HISTOGRAM,STYLE_SOLID,3,clrLime);
   SetIndexBuffer(1,UpFade);  SetIndexStyle(1,DRAW_HISTOGRAM,STYLE_SOLID,3,clrDarkGreen);
   SetIndexBuffer(2,DnGrow);  SetIndexStyle(2,DRAW_HISTOGRAM,STYLE_SOLID,3,clrRed);
   SetIndexBuffer(3,DnFade);  SetIndexStyle(3,DRAW_HISTOGRAM,STYLE_SOLID,3,clrMaroon);
   SetIndexBuffer(4,Macro);   SetIndexStyle(4,DRAW_LINE,STYLE_SOLID,2,clrDodgerBlue);
   SetIndexBuffer(5,BuyDot);  SetIndexStyle(5,DRAW_ARROW,STYLE_SOLID,2,clrAqua);
   SetIndexBuffer(6,SellDot); SetIndexStyle(6,DRAW_ARROW,STYLE_SOLID,2,clrOrange);
   SetIndexArrow(5,159);
   SetIndexArrow(6,159);
   SetIndexBuffer(7,Raw);
   SetIndexBuffer(8,State);
   SetIndexBuffer(9,EmaF);
   SetIndexBuffer(10,EmaS);
   SetIndexBuffer(11,EmaM);
   SetIndexBuffer(12,EmaL);
   SetIndexLabel(0,"Hist up (growing)");
   SetIndexLabel(1,"Hist up (fading)");
   SetIndexLabel(2,"Hist down (growing)");
   SetIndexLabel(3,"Hist down (fading)");
   SetIndexLabel(4,"Macro (slow-mid)");
   SetIndexLabel(5,"Buy");
   SetIndexLabel(6,"Sell");
   for(int k=7; k<13; k++)
      SetIndexLabel(k,NULL);
   IndicatorShortName(Name);
   IndicatorDigits(2);
   return(INIT_SUCCEEDED);
  }

//+------------------------------------------------------------------+
void OnDeinit(const int reason)
  {
   ObjectDelete(0,LabelName);
  }

//+------------------------------------------------------------------+
void UpdateLabel(const int st)
  {
   int win=WindowFind(Name);
   if(win<0)
      return;
   if(ObjectFind(0,LabelName)<0)
     {
      ObjectCreate(0,LabelName,OBJ_LABEL,win,0,0);
      ObjectSetInteger(0,LabelName,OBJPROP_CORNER,CORNER_LEFT_UPPER);
      ObjectSetInteger(0,LabelName,OBJPROP_XDISTANCE,6);
      ObjectSetInteger(0,LabelName,OBJPROP_YDISTANCE,4);
      ObjectSetInteger(0,LabelName,OBJPROP_FONTSIZE,9);
      ObjectSetInteger(0,LabelName,OBJPROP_SELECTABLE,false);
     }
   string txt="NEUTRO";
   color  clr=clrGray;
   if(st==2)
     {
      txt="COMPRA FORTE";
      clr=clrLime;
     }
   else if(st==1)
     {
      txt="COMPRA";
      clr=clrSeaGreen;
     }
   else if(st==-1)
     {
      txt="VENDA";
      clr=clrFireBrick;
     }
   else if(st==-2)
     {
      txt="VENDA FORTE";
      clr=clrRed;
     }
   ObjectSetString(0,LabelName,OBJPROP_TEXT,txt);
   ObjectSetInteger(0,LabelName,OBJPROP_COLOR,clr);
  }

//+------------------------------------------------------------------+
bool VolumeAbove(const int i,const long &v[])
  {
   if(!UseVolume)
      return(true);
   if(i<VolumeBars)
      return(false);
   double s=0;
   for(int k=1; k<=VolumeBars; k++)
      s+=(double)v[i-k];
   return((double)v[i]>s/VolumeBars);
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
   ArraySetAsSeries(close,false);
   ArraySetAsSeries(tick_volume,false);
   ArraySetAsSeries(UpGrow,false); ArraySetAsSeries(UpFade,false);
   ArraySetAsSeries(DnGrow,false); ArraySetAsSeries(DnFade,false);
   ArraySetAsSeries(Macro,false);  ArraySetAsSeries(BuyDot,false);
   ArraySetAsSeries(SellDot,false); ArraySetAsSeries(Raw,false);
   ArraySetAsSeries(State,false);  ArraySetAsSeries(EmaF,false);
   ArraySetAsSeries(EmaS,false);   ArraySetAsSeries(EmaM,false);
   ArraySetAsSeries(EmaL,false);

   double aF=2.0/(FastLength+1);
   double aS=2.0/(SlowLength+1);
   double aM=2.0/(MidLength+1);
   double aL=2.0/(LongLength+1);
   int first=(prev_calculated>1) ? prev_calculated-1 : 0;

   for(int i=first; i<rates_total; i++)
     {
      double c=close[i];
      if(i==0)
        {
         EmaF[i]=c;
         EmaS[i]=c;
         EmaM[i]=c;
         EmaL[i]=c;
        }
      else
        {
         EmaF[i]=aF*c+(1-aF)*EmaF[i-1];
         EmaS[i]=aS*c+(1-aS)*EmaS[i-1];
         EmaM[i]=aM*c+(1-aM)*EmaM[i-1];
         EmaL[i]=aL*c+(1-aL)*EmaL[i-1];
        }
      double unit=(BrickPoints>0) ? BrickPoints*Point : TcBodyUnit(i,UnitBars,open,close);
      double h=(EmaF[i]-EmaS[i])/unit;
      Raw[i]=h;
      Macro[i]=(EmaS[i]-EmaM[i])/unit;

      double hp=(i>0) ? Raw[i-1] : h;
      UpGrow[i]=EMPTY_VALUE;
      UpFade[i]=EMPTY_VALUE;
      DnGrow[i]=EMPTY_VALUE;
      DnFade[i]=EMPTY_VALUE;
      if(h>=0)
        {
         if(h>=hp)
            UpGrow[i]=h;
         else
            UpFade[i]=h;
        }
      else
        {
         if(h<=hp)
            DnGrow[i]=h;
         else
            DnFade[i]=h;
        }

      int st=0;
      if(h>0 && EmaS[i]>EmaM[i])
         st=(EmaM[i]>EmaL[i]) ? 2 : 1;
      else if(h<0 && EmaS[i]<EmaM[i])
         st=(EmaM[i]<EmaL[i]) ? -2 : -1;
      State[i]=st;

      // Dots only on closed bars, once the long EMA has had time to settle
      BuyDot[i]=EMPTY_VALUE;
      SellDot[i]=EMPTY_VALUE;
      if(i>=LongLength+3 && i<rates_total-1)
        {
         double h1=Raw[i-1];
         double h2=Raw[i-2];
         double ext=(c-EmaS[i])/unit;
         bool upTrend=(EmaS[i]>EmaM[i]) && (!Require200 || EmaM[i]>EmaL[i]);
         bool dnTrend=(EmaS[i]<EmaM[i]) && (!Require200 || EmaM[i]<EmaL[i]);
         bool buyCross=(h>0) && (h1<=0);
         bool buyPull=(h>MinHist) && (h1>0) && (h1<h) && (h2>h1);
         bool sellCross=(h<0) && (h1>=0);
         bool sellPull=(h<-MinHist) && (h1<0) && (h1>h) && (h2<h1);
         if(upTrend && (buyCross || buyPull) && ext<=MaxExtension && VolumeAbove(i,tick_volume))
            BuyDot[i]=h;
         if(dnTrend && (sellCross || sellPull) && -ext<=MaxExtension && VolumeAbove(i,tick_volume))
            SellDot[i]=h;
        }
     }

   int last=rates_total-2;
   UpdateLabel((int)State[last]);

   if(prev_calculated>0 && time[last]!=LastAlert && (BuyDot[last]!=EMPTY_VALUE || SellDot[last]!=EMPTY_VALUE))
     {
      LastAlert=time[last];
      string msg=StringFormat("%s TrendHisto: %s signal",Symbol(),(BuyDot[last]!=EMPTY_VALUE) ? "BUY" : "SELL");
      if(AlertPopup)
         Alert(msg);
      if(AlertPush)
         SendNotification(msg);
     }
   return(rates_total);
  }
//+------------------------------------------------------------------+
