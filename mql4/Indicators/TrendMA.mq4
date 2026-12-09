//+------------------------------------------------------------------+
//|                                                      TrendMA.mq4 |
//|                                                     Internal use |
//+------------------------------------------------------------------+
#property copyright   "Internal use"
#property version     "1.00"
#property description "EMA 14/21/100/200, VWAP, VWMA and an ATR trailing line (supertrend style) on the"
#property description "price chart, with a -6..+6 confluence score, arrows and a trend label."
#property description "For time and renko charts. Pair it with TrendHisto in a sub-window."
#property strict
#property indicator_chart_window
#property indicator_buffers 10

#include <Trend/Common.mqh>

enum TrailBaseKind
  {
   BASE_EMA_FAST, // EMA of FastLength
   BASE_EMA_SLOW, // EMA of SlowLength
   BASE_VWMA,     // the VWMA
   BASE_MEDIAN    // (high + low) / 2
  };

input int                FastLength    = 14;            // Fast EMA length
input int                SlowLength    = 21;            // Slow EMA length
input int                MidLength     = 100;           // Mid EMA length
input int                LongLength    = 200;           // Long EMA length
input color              FastColor     = clrAqua;       // Fast EMA colour
input color              SlowColor     = clrYellow;     // Slow EMA colour
input color              MidColor      = clrOrange;     // Mid EMA colour
input color              LongColor     = clrMagenta;    // Long EMA colour
input int                FastWidth     = 2;             // Fast EMA width
input int                SlowWidth     = 2;             // Slow EMA width
input int                MidWidth      = 3;             // Mid EMA width
input int                LongWidth     = 4;             // Long EMA width
input bool               ShowVwap      = true;          // Draw the VWAP
input VwapAnchor         VwapAnchorBy  = ANCHOR_DAILY;  // VWAP anchor
input int                ResetHour     = 0;             // Server hour a daily, weekly or monthly VWAP restarts
input int                VwapBars      = 100;           // Bars of the rolling VWAP
input ENUM_APPLIED_PRICE VwapPrice     = PRICE_TYPICAL; // Price the VWAP averages
input color              VwapColor     = clrDodgerBlue; // VWAP colour
input bool               ShowVwma      = true;          // Draw the VWMA
input int                VwmaLength    = 21;            // VWMA length
input ENUM_APPLIED_PRICE VwmaPrice     = PRICE_CLOSE;   // Price the VWMA averages
input color              VwmaColor     = clrSilver;     // VWMA colour
input bool               ShowTrail     = true;          // Draw the ATR trailing line
input TrailBaseKind      TrailBase     = BASE_EMA_SLOW; // Middle of the trailing line
input int                AtrLength     = 10;            // ATR length
input double             AtrMultiplier = 2.0;           // ATR multiple of the trailing distance
input int                SignalScore   = 5;             // |score| that fires an arrow (1 to 6)
input bool               ShowArrows    = true;          // Arrows when the score reaches SignalScore
input bool               ShowLabel     = true;          // Trend label in the corner
input bool               AlertPopup    = true;          // Popup alert on a new arrow
input bool               AlertPush     = false;         // Push notification on a new arrow

double EmaFast[];     // 0
double EmaSlow[];     // 1
double EmaMid[];      // 2
double EmaLong[];     // 3
double VwapLine[];    // 4
double VwmaLine[];    // 5
double TrailUp[];     // 6 trailing line under price (uptrend)
double TrailDn[];     // 7 trailing line over price (downtrend)
double BuyArrow[];    // 8
double SellArrow[];   // 9
double Atr[];         // 10
double FinalUp[];     // 11
double FinalDn[];     // 12
double Dir[];         // 13 +1 up, -1 down
double Score[];       // 14 -6..+6
double SessVol[];     // 15 running sums of the current VWAP period
double SessPriceVol[];// 16
double SessPriceSq[]; // 17

string   LabelMain = "TrendMA_label";
string   LabelParts = "TrendMA_parts";
datetime LastAlert = 0;

//+------------------------------------------------------------------+
int OnInit()
  {
   if(FastLength<1 || SlowLength<1 || MidLength<1 || LongLength<1 || AtrLength<1 ||
      VwapBars<2 || VwmaLength<2 || AtrMultiplier<=0 || SignalScore<1 || SignalScore>6 ||
      ResetHour<0 || ResetHour>23)
     {
      Alert("TrendMA: lengths must be positive (VWAP bars and VWMA at least 2), the ATR multiple above 0, the score 1 to 6 and the reset hour 0 to 23.");
      return(INIT_PARAMETERS_INCORRECT);
     }
   IndicatorBuffers(18);
   SetIndexBuffer(0,EmaFast);   SetIndexStyle(0,DRAW_LINE,STYLE_SOLID,FastWidth,FastColor);
   SetIndexBuffer(1,EmaSlow);   SetIndexStyle(1,DRAW_LINE,STYLE_SOLID,SlowWidth,SlowColor);
   SetIndexBuffer(2,EmaMid);    SetIndexStyle(2,DRAW_LINE,STYLE_SOLID,MidWidth,MidColor);
   SetIndexBuffer(3,EmaLong);   SetIndexStyle(3,DRAW_LINE,STYLE_SOLID,LongWidth,LongColor);
   SetIndexBuffer(4,VwapLine);  SetIndexStyle(4,ShowVwap ? DRAW_LINE : DRAW_NONE,STYLE_SOLID,3,VwapColor);
   SetIndexBuffer(5,VwmaLine);  SetIndexStyle(5,ShowVwma ? DRAW_LINE : DRAW_NONE,STYLE_DOT,1,VwmaColor);
   SetIndexBuffer(6,TrailUp);   SetIndexStyle(6,ShowTrail ? DRAW_LINE : DRAW_NONE,STYLE_SOLID,2,clrLime);
   SetIndexBuffer(7,TrailDn);   SetIndexStyle(7,ShowTrail ? DRAW_LINE : DRAW_NONE,STYLE_SOLID,2,clrRed);
   SetIndexBuffer(8,BuyArrow);  SetIndexStyle(8,ShowArrows ? DRAW_ARROW : DRAW_NONE,STYLE_SOLID,3,clrLime);
   SetIndexBuffer(9,SellArrow); SetIndexStyle(9,ShowArrows ? DRAW_ARROW : DRAW_NONE,STYLE_SOLID,3,clrRed);
   SetIndexArrow(8,233);
   SetIndexArrow(9,234);
   SetIndexBuffer(10,Atr);
   SetIndexBuffer(11,FinalUp);
   SetIndexBuffer(12,FinalDn);
   SetIndexBuffer(13,Dir);
   SetIndexBuffer(14,Score);
   SetIndexBuffer(15,SessVol);
   SetIndexBuffer(16,SessPriceVol);
   SetIndexBuffer(17,SessPriceSq);

   SetIndexLabel(0,StringFormat("EMA %d",FastLength));
   SetIndexLabel(1,StringFormat("EMA %d",SlowLength));
   SetIndexLabel(2,StringFormat("EMA %d",MidLength));
   SetIndexLabel(3,StringFormat("EMA %d",LongLength));
   SetIndexLabel(4,(VwapAnchorBy==ANCHOR_ROLLING) ? StringFormat("VWAP (%d bars)",VwapBars) : "VWAP");
   SetIndexLabel(5,StringFormat("VWMA %d",VwmaLength));
   SetIndexLabel(6,"Trail up");
   SetIndexLabel(7,"Trail down");
   SetIndexLabel(8,"Buy");
   SetIndexLabel(9,"Sell");
   for(int k=10; k<18; k++)
      SetIndexLabel(k,NULL);
   IndicatorShortName("TrendMA");
   return(INIT_SUCCEEDED);
  }

//+------------------------------------------------------------------+
void OnDeinit(const int reason)
  {
   ObjectDelete(0,LabelMain);
   ObjectDelete(0,LabelParts);
  }

//+------------------------------------------------------------------+
void PutLabel(const string name,const int y,const string text,const color clr,const int size)
  {
   if(ObjectFind(0,name)<0)
     {
      ObjectCreate(0,name,OBJ_LABEL,0,0,0);
      ObjectSetInteger(0,name,OBJPROP_CORNER,CORNER_LEFT_UPPER);
      ObjectSetInteger(0,name,OBJPROP_XDISTANCE,8);
      ObjectSetInteger(0,name,OBJPROP_SELECTABLE,false);
      ObjectSetString(0,name,OBJPROP_FONT,"Arial");
     }
   ObjectSetInteger(0,name,OBJPROP_YDISTANCE,y);
   ObjectSetInteger(0,name,OBJPROP_FONTSIZE,size);
   ObjectSetInteger(0,name,OBJPROP_COLOR,clr);
   ObjectSetString(0,name,OBJPROP_TEXT,text);
  }

//+------------------------------------------------------------------+
string Mark(const int s)
  {
   return((s>0) ? "+" : ((s<0) ? "-" : "0"));
  }

//+------------------------------------------------------------------+
void UpdateLabel(const int i,const double c)
  {
   int s=(int)Score[i];
   string txt="NEUTRO";
   color  clr=clrGray;
   if(s>=5)
     {
      txt="COMPRA FORTE";
      clr=clrLime;
     }
   else if(s>=3)
     {
      txt="COMPRA";
      clr=clrSeaGreen;
     }
   else if(s<=-5)
     {
      txt="VENDA FORTE";
      clr=clrRed;
     }
   else if(s<=-3)
     {
      txt="VENDA";
      clr=clrFireBrick;
     }
   PutLabel(LabelMain,18,StringFormat("%s   score %+d",txt,s),clr,12);

   int pFs=TcSign(EmaFast[i],EmaSlow[i]);
   int pSm=TcSign(EmaSlow[i],EmaMid[i]);
   int pML=TcSign(EmaMid[i],EmaLong[i]);
   int pVp=(VwapLine[i]!=EMPTY_VALUE) ? TcSign(c,VwapLine[i]) : 0;
   int pVw=(VwmaLine[i]!=EMPTY_VALUE) ? TcSign(c,VwmaLine[i]) : 0;
   int pTr=(int)Dir[i];
   PutLabel(LabelParts,38,StringFormat("%d/%d %s  %d/%d %s  %d/%d %s  VWAP %s  VWMA %s  TRAIL %s",
            FastLength,SlowLength,Mark(pFs),SlowLength,MidLength,Mark(pSm),MidLength,LongLength,Mark(pML),
            Mark(pVp),Mark(pVw),Mark(pTr)),clrSilver,9);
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
   ArraySetAsSeries(EmaFast,false);  ArraySetAsSeries(EmaSlow,false);
   ArraySetAsSeries(EmaMid,false);   ArraySetAsSeries(EmaLong,false);
   ArraySetAsSeries(VwapLine,false); ArraySetAsSeries(VwmaLine,false);
   ArraySetAsSeries(TrailUp,false);  ArraySetAsSeries(TrailDn,false);
   ArraySetAsSeries(BuyArrow,false); ArraySetAsSeries(SellArrow,false);
   ArraySetAsSeries(Atr,false);      ArraySetAsSeries(FinalUp,false);
   ArraySetAsSeries(FinalDn,false);  ArraySetAsSeries(Dir,false);
   ArraySetAsSeries(Score,false);    ArraySetAsSeries(SessVol,false);
   ArraySetAsSeries(SessPriceVol,false); ArraySetAsSeries(SessPriceSq,false);

   double aF=2.0/(FastLength+1);
   double aS=2.0/(SlowLength+1);
   double aM=2.0/(MidLength+1);
   double aL=2.0/(LongLength+1);
   int first=(prev_calculated>1) ? prev_calculated-1 : 0;

   for(int i=first; i<rates_total; i++)
     {
      double c=close[i];

      // Moving averages and ATR
      double tr=high[i]-low[i];
      if(i==0)
        {
         EmaFast[i]=c;
         EmaSlow[i]=c;
         EmaMid[i]=c;
         EmaLong[i]=c;
         Atr[i]=tr;
        }
      else
        {
         EmaFast[i]=aF*c+(1-aF)*EmaFast[i-1];
         EmaSlow[i]=aS*c+(1-aS)*EmaSlow[i-1];
         EmaMid[i]=aM*c+(1-aM)*EmaMid[i-1];
         EmaLong[i]=aL*c+(1-aL)*EmaLong[i-1];
         tr=MathMax(tr,MathMax(MathAbs(high[i]-close[i-1]),MathAbs(low[i]-close[i-1])));
         Atr[i]=(Atr[i-1]*(AtrLength-1)+tr)/AtrLength;
        }

      // VWAP, left empty on the first bar of a period so the line breaks between periods
      double vwap=0,sd=0;
      bool   ok;
      if(VwapAnchorBy==ANCHOR_ROLLING)
         ok=TcVwapWindow(i,VwapBars,VwapPrice,open,high,low,close,tick_volume,vwap,sd);
      else
        {
         bool restart=(i==0) || TcPeriodKey(time[i],VwapAnchorBy,ResetHour)!=TcPeriodKey(time[i-1],VwapAnchorBy,ResetHour);
         double price=TcPrice(VwapPrice,open[i],high[i],low[i],close[i]);
         ok=TcVwapSession(i,restart,price,(double)tick_volume[i],SessVol,SessPriceVol,SessPriceSq,vwap,sd);
         if(restart)
            ok=false;
        }
      VwapLine[i]=ok ? vwap : EMPTY_VALUE;
      VwmaLine[i]=TcVwma(i,VwmaLength,VwmaPrice,open,high,low,close,tick_volume);

      // ATR trailing line (supertrend logic on a chosen middle)
      double mid=EmaSlow[i];
      if(TrailBase==BASE_EMA_FAST)
         mid=EmaFast[i];
      else if(TrailBase==BASE_VWMA && VwmaLine[i]!=EMPTY_VALUE)
         mid=VwmaLine[i];
      else if(TrailBase==BASE_MEDIAN)
         mid=(high[i]+low[i])/2.0;
      double up=mid-AtrMultiplier*Atr[i];
      double dn=mid+AtrMultiplier*Atr[i];
      if(i==0)
        {
         FinalUp[i]=up;
         FinalDn[i]=dn;
         Dir[i]=1;
        }
      else
        {
         FinalUp[i]=(close[i-1]>FinalUp[i-1]) ? MathMax(up,FinalUp[i-1]) : up;
         FinalDn[i]=(close[i-1]<FinalDn[i-1]) ? MathMin(dn,FinalDn[i-1]) : dn;
         Dir[i]=Dir[i-1];
         if(Dir[i-1]<0 && c>FinalDn[i-1])
            Dir[i]=1;
         else if(Dir[i-1]>0 && c<FinalUp[i-1])
            Dir[i]=-1;
        }
      TrailUp[i]=EMPTY_VALUE;
      TrailDn[i]=EMPTY_VALUE;
      if(i>=AtrLength)
        {
         if(Dir[i]>0)
            TrailUp[i]=FinalUp[i];
         else
            TrailDn[i]=FinalDn[i];
        }

      // Confluence score, -6..+6
      int s=TcSign(EmaFast[i],EmaSlow[i])+TcSign(EmaSlow[i],EmaMid[i])+TcSign(EmaMid[i],EmaLong[i])+(int)Dir[i];
      if(VwapLine[i]!=EMPTY_VALUE)
         s+=TcSign(c,VwapLine[i]);
      if(VwmaLine[i]!=EMPTY_VALUE)
         s+=TcSign(c,VwmaLine[i]);
      Score[i]=s;

      // Arrows only on closed bars, when the score reaches the threshold
      BuyArrow[i]=EMPTY_VALUE;
      SellArrow[i]=EMPTY_VALUE;
      if(i>=LongLength && i<rates_total-1)
        {
         if(Score[i]>=SignalScore && Score[i-1]<SignalScore)
            BuyArrow[i]=low[i]-0.5*Atr[i];
         if(Score[i]<=-SignalScore && Score[i-1]>-SignalScore)
            SellArrow[i]=high[i]+0.5*Atr[i];
        }
     }

   int last=rates_total-2;
   if(ShowLabel)
      UpdateLabel(last,close[last]);
   else
     {
      ObjectDelete(0,LabelMain);
      ObjectDelete(0,LabelParts);
     }

   if(prev_calculated>0 && time[last]!=LastAlert && (BuyArrow[last]!=EMPTY_VALUE || SellArrow[last]!=EMPTY_VALUE))
     {
      LastAlert=time[last];
      string msg=StringFormat("%s TrendMA: %s, score %+d",Symbol(),(BuyArrow[last]!=EMPTY_VALUE) ? "BUY" : "SELL",(int)Score[last]);
      if(AlertPopup)
         Alert(msg);
      if(AlertPush)
         SendNotification(msg);
     }
   return(rates_total);
  }
//+------------------------------------------------------------------+
