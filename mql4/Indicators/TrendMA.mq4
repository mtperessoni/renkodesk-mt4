//+------------------------------------------------------------------+
//|                                                      TrendMA.mq4 |
//|                                                     Internal use |
//+------------------------------------------------------------------+
#property copyright   "Internal use"
#property version     "2.00"
#property description "EMA 14/21/100/200, VWAP and a bordered VWMA on the price chart, a GMMA trend regime"
#property description "(groups separated and widening), arrows on the brick that resumes the trend after a"
#property description "pullback, and a label with the reason. For time and renko charts."
#property strict
#property indicator_chart_window
#property indicator_buffers 21

#include <Trend/Common.mqh>

enum ArrowKind
  {
   ARROW_PULLBACK, // the brick that resumes the trend after a pullback
   ARROW_SCORE,    // the bar where the score reaches SignalScore
   ARROW_NONE      // no arrows
  };

input int                FastLength      = 14;            // Fast EMA length
input int                SlowLength      = 21;            // Slow EMA length
input int                MidLength       = 100;           // Mid EMA length
input int                LongLength      = 200;           // Long EMA length
input color              FastColor       = clrAqua;       // Fast EMA colour
input ENUM_LINE_STYLE    FastStyle       = STYLE_DOT;     // Fast EMA style (MT4 draws dotted only at width 1)
input int                FastWidth       = 1;             // Fast EMA width
input color              SlowColor       = clrYellow;     // Slow EMA colour
input ENUM_LINE_STYLE    SlowStyle       = STYLE_DOT;     // Slow EMA style
input int                SlowWidth       = 1;             // Slow EMA width
input color              MidColor        = clrOrange;     // Mid EMA colour
input ENUM_LINE_STYLE    MidStyle        = STYLE_SOLID;   // Mid EMA style
input int                MidWidth        = 2;             // Mid EMA width
input color              LongColor       = clrMagenta;    // Long EMA colour
input ENUM_LINE_STYLE    LongStyle       = STYLE_SOLID;   // Long EMA style
input int                LongWidth       = 3;             // Long EMA width
input bool               ShowVwap        = true;          // Draw the VWAP
input VwapAnchor         VwapAnchorBy    = ANCHOR_DAILY;  // VWAP anchor
input int                ResetHour       = 0;             // Server hour a daily, weekly or monthly VWAP restarts
input int                VwapBars        = 100;           // Bars of the rolling VWAP
input ENUM_APPLIED_PRICE VwapPrice       = PRICE_TYPICAL; // Price the VWAP averages
input color              VwapColor       = clrDodgerBlue; // VWAP colour
input int                VwapWidth       = 2;             // VWAP width
input bool               ShowVwma        = true;          // Draw the VWMA
input int                VwmaLength      = 21;            // VWMA length
input ENUM_APPLIED_PRICE VwmaPrice       = PRICE_CLOSE;   // Price the VWMA averages
input color              VwmaColor       = clrWhite;      // VWMA colour
input ENUM_LINE_STYLE    VwmaStyle       = STYLE_DOT;     // VWMA style
input color              VwmaBorderColor = clrDimGray;    // VWMA border colour
input int                VwmaBorderWidth = 5;             // VWMA border width, 0 = no border
input bool               ShowGmma        = false;         // Draw the 12 GMMA lines (the regime is computed either way)
input color              GmmaShortColor  = clrMediumSeaGreen; // GMMA short group colour (3 to 15)
input color              GmmaLongColor   = clrIndianRed;  // GMMA long group colour (30 to 60)
input int                WideningBars    = 3;             // Bars back the long group's width is compared with
input ArrowKind          ArrowMode       = ARROW_PULLBACK;// What draws an arrow
input int                PullbackBars    = 6;             // Bricks back a pullback to the fast EMA counts
input bool               RequireWidening = true;          // Pullback arrows only while the GMMA long group widens
input bool               RequireVwap     = false;         // Pullback arrows only on the trend side of the VWAP
input int                SignalScore     = 5;             // Score (1 to 5) that fires an arrow in ARROW_SCORE mode
input bool               ShowLabel       = true;          // Trend label in the corner
input bool               AlertPopup      = true;          // Popup alert on a new arrow
input bool               AlertPush       = false;         // Push notification on a new arrow

// Guppy's lengths: the short group follows traders, the long group investors.
int GmmaLengths[12]={3,5,8,10,12,15,30,35,40,45,50,60};

double G0[],G1[],G2[],G3[],G4[],G5[];   // 0-5   GMMA short group
double G6[],G7[],G8[],G9[],G10[],G11[]; // 6-11  GMMA long group
double VwmaBorder[]; // 12 drawn under the VWMA
double EmaLong[];    // 13
double EmaMid[];     // 14
double VwapLine[];   // 15
double EmaSlow[];    // 16
double EmaFast[];    // 17
double VwmaLine[];   // 18
double BuyArrow[];   // 19
double SellArrow[];  // 20
double Score[];      // 21 -5..+5
double Regime[];     // 22 -2..+2
double SessVol[];    // 23 running sums of the current VWAP period
double SessPriceVol[]; // 24
double SessPriceSq[];  // 25

string   LabelMain   = "TrendMA_label";
string   LabelParts  = "TrendMA_parts";
string   LabelSignal = "TrendMA_signal";
string   LabelReason = "TrendMA_reason";
datetime LastAlert   = 0;

//+------------------------------------------------------------------+
double GGet(const int g,const int i)
  {
   switch(g)
     {
      case 0: return(G0[i]);
      case 1: return(G1[i]);
      case 2: return(G2[i]);
      case 3: return(G3[i]);
      case 4: return(G4[i]);
      case 5: return(G5[i]);
      case 6: return(G6[i]);
      case 7: return(G7[i]);
      case 8: return(G8[i]);
      case 9: return(G9[i]);
      case 10: return(G10[i]);
     }
   return(G11[i]);
  }

//+------------------------------------------------------------------+
void GSet(const int g,const int i,const double v)
  {
   switch(g)
     {
      case 0: G0[i]=v; break;
      case 1: G1[i]=v; break;
      case 2: G2[i]=v; break;
      case 3: G3[i]=v; break;
      case 4: G4[i]=v; break;
      case 5: G5[i]=v; break;
      case 6: G6[i]=v; break;
      case 7: G7[i]=v; break;
      case 8: G8[i]=v; break;
      case 9: G9[i]=v; break;
      case 10: G10[i]=v; break;
      default: G11[i]=v; break;
     }
  }

//+------------------------------------------------------------------+
double LongGroupWidth(const int i)
  {
   double lo=GGet(6,i),hi=lo;
   for(int g=7; g<12; g++)
     {
      lo=MathMin(lo,GGet(g,i));
      hi=MathMax(hi,GGet(g,i));
     }
   return(hi-lo);
  }

//+------------------------------------------------------------------+
int OnInit()
  {
   if(FastLength<1 || SlowLength<1 || MidLength<1 || LongLength<1 || VwapBars<2 || VwmaLength<2 ||
      ResetHour<0 || ResetHour>23 || WideningBars<1 || PullbackBars<1 || SignalScore<1 || SignalScore>5 ||
      FastWidth<1 || SlowWidth<1 || MidWidth<1 || LongWidth<1 || VwapWidth<1 || VwmaBorderWidth<0)
     {
      Alert("TrendMA: lengths, widths and bar counts must be positive (VWAP bars and VWMA at least 2), the score 1 to 5 and the reset hour 0 to 23.");
      return(INIT_PARAMETERS_INCORRECT);
     }
   IndicatorBuffers(26);
   SetIndexBuffer(0,G0);  SetIndexBuffer(1,G1);  SetIndexBuffer(2,G2);
   SetIndexBuffer(3,G3);  SetIndexBuffer(4,G4);  SetIndexBuffer(5,G5);
   SetIndexBuffer(6,G6);  SetIndexBuffer(7,G7);  SetIndexBuffer(8,G8);
   SetIndexBuffer(9,G9);  SetIndexBuffer(10,G10); SetIndexBuffer(11,G11);
   for(int g=0; g<12; g++)
     {
      SetIndexStyle(g,ShowGmma ? DRAW_LINE : DRAW_NONE,STYLE_SOLID,1,(g<6) ? GmmaShortColor : GmmaLongColor);
      SetIndexLabel(g,StringFormat("GMMA %d",GmmaLengths[g]));
     }
   SetIndexBuffer(12,VwmaBorder);
   SetIndexStyle(12,(ShowVwma && VwmaBorderWidth>0) ? DRAW_LINE : DRAW_NONE,STYLE_SOLID,MathMax(VwmaBorderWidth,1),VwmaBorderColor);
   SetIndexBuffer(13,EmaLong);  SetIndexStyle(13,DRAW_LINE,LongStyle,LongWidth,LongColor);
   SetIndexBuffer(14,EmaMid);   SetIndexStyle(14,DRAW_LINE,MidStyle,MidWidth,MidColor);
   SetIndexBuffer(15,VwapLine); SetIndexStyle(15,ShowVwap ? DRAW_LINE : DRAW_NONE,STYLE_SOLID,VwapWidth,VwapColor);
   SetIndexBuffer(16,EmaSlow);  SetIndexStyle(16,DRAW_LINE,SlowStyle,SlowWidth,SlowColor);
   SetIndexBuffer(17,EmaFast);  SetIndexStyle(17,DRAW_LINE,FastStyle,FastWidth,FastColor);
   SetIndexBuffer(18,VwmaLine); SetIndexStyle(18,ShowVwma ? DRAW_LINE : DRAW_NONE,VwmaStyle,1,VwmaColor);
   SetIndexBuffer(19,BuyArrow); SetIndexStyle(19,(ArrowMode!=ARROW_NONE) ? DRAW_ARROW : DRAW_NONE,STYLE_SOLID,3,clrLime);
   SetIndexBuffer(20,SellArrow);SetIndexStyle(20,(ArrowMode!=ARROW_NONE) ? DRAW_ARROW : DRAW_NONE,STYLE_SOLID,3,clrRed);
   SetIndexArrow(19,233);
   SetIndexArrow(20,234);
   SetIndexBuffer(21,Score);
   SetIndexBuffer(22,Regime);
   SetIndexBuffer(23,SessVol);
   SetIndexBuffer(24,SessPriceVol);
   SetIndexBuffer(25,SessPriceSq);

   SetIndexLabel(12,NULL);
   SetIndexLabel(13,StringFormat("EMA %d",LongLength));
   SetIndexLabel(14,StringFormat("EMA %d",MidLength));
   SetIndexLabel(15,(VwapAnchorBy==ANCHOR_ROLLING) ? StringFormat("VWAP (%d bars)",VwapBars) : "VWAP");
   SetIndexLabel(16,StringFormat("EMA %d",SlowLength));
   SetIndexLabel(17,StringFormat("EMA %d",FastLength));
   SetIndexLabel(18,StringFormat("VWMA %d",VwmaLength));
   SetIndexLabel(19,"Buy");
   SetIndexLabel(20,"Sell");
   for(int k=21; k<26; k++)
      SetIndexLabel(k,NULL);
   IndicatorShortName("TrendMA");
   return(INIT_SUCCEEDED);
  }

//+------------------------------------------------------------------+
void OnDeinit(const int reason)
  {
   ObjectDelete(0,LabelMain);
   ObjectDelete(0,LabelParts);
   ObjectDelete(0,LabelSignal);
   ObjectDelete(0,LabelReason);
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
string RegimeText(const int r)
  {
   switch(r)
     {
      case 2:  return("ALTA - TENDENCIA ABRINDO");
      case 1:  return("ALTA - TENDENCIA FECHANDO");
      case -1: return("BAIXA - TENDENCIA FECHANDO");
      case -2: return("BAIXA - TENDENCIA ABRINDO");
     }
   return("SEM TENDENCIA - GMMA ENTRELACADO");
  }

//+------------------------------------------------------------------+
color RegimeColor(const int r)
  {
   switch(r)
     {
      case 2:  return(clrLime);
      case 1:  return(clrSeaGreen);
      case -1: return(clrFireBrick);
      case -2: return(clrRed);
     }
   return(clrGray);
  }

//+------------------------------------------------------------------+
string Reason(const int k,const bool buy,const double c)
  {
   if(ArrowMode==ARROW_SCORE)
      return(StringFormat("placar %+d",(int)Score[k]));
   string s="retomada";
   int r=(int)Regime[k];
   s+=(MathAbs(r)==2) ? ", tendencia abrindo" : ", tendencia fechando";
   if(VwapLine[k]!=EMPTY_VALUE)
      s+=((c>VwapLine[k])==buy) ? ", VWAP a favor" : ", VWAP contra";
   return(s);
  }

//+------------------------------------------------------------------+
void UpdateLabel(const int last,const double &close[])
  {
   int r=(int)Regime[last];
   PutLabel(LabelMain,18,StringFormat("%s   placar %+d",RegimeText(r),(int)Score[last]),RegimeColor(r),11);

   double c=close[last];
   int pVp=(VwapLine[last]!=EMPTY_VALUE) ? TcSign(c,VwapLine[last]) : 0;
   int pVw=(VwmaLine[last]!=EMPTY_VALUE) ? TcSign(c,VwmaLine[last]) : 0;
   PutLabel(LabelParts,36,StringFormat("%d/%d %s   %d/%d %s   %d/%d %s   VWAP %s   VWMA %s",
            FastLength,SlowLength,Mark(TcSign(EmaFast[last],EmaSlow[last])),
            SlowLength,MidLength,Mark(TcSign(EmaSlow[last],EmaMid[last])),
            MidLength,LongLength,Mark(TcSign(EmaMid[last],EmaLong[last])),Mark(pVp),Mark(pVw)),clrSilver,9);

   // MT4 cuts a label's text at 63 characters, so the signal and its reason take a line each.
   string txt="ULTIMO SINAL: nenhum nos ultimos 500 tijolos";
   string why="";
   color  clr=clrGray;
   for(int k=last; k>=0 && k>last-500; k--)
     {
      if(BuyArrow[k]==EMPTY_VALUE && SellArrow[k]==EMPTY_VALUE)
         continue;
      bool buy=(BuyArrow[k]!=EMPTY_VALUE);
      txt=StringFormat("ULTIMO SINAL: %s, ha %d tijolos",buy ? "COMPRA" : "VENDA",last-k);
      why="motivo: "+Reason(k,buy,close[k]);
      clr=buy ? clrLime : clrRed;
      break;
     }
   PutLabel(LabelSignal,52,txt,clr,9);
   PutLabel(LabelReason,66,why,clr,9);
  }

//+------------------------------------------------------------------+
bool PulledBack(const int i,const bool buy,const double &open[],const double &close[])
  {
   for(int k=i-PullbackBars; k<i; k++)
     {
      if(k<0)
         continue;
      if(buy && close[k]<open[k] && close[k]<=EmaFast[k])
         return(true);
      if(!buy && close[k]>open[k] && close[k]>=EmaFast[k])
         return(true);
     }
   return(false);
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
   ArraySetAsSeries(G0,false);  ArraySetAsSeries(G1,false);  ArraySetAsSeries(G2,false);
   ArraySetAsSeries(G3,false);  ArraySetAsSeries(G4,false);  ArraySetAsSeries(G5,false);
   ArraySetAsSeries(G6,false);  ArraySetAsSeries(G7,false);  ArraySetAsSeries(G8,false);
   ArraySetAsSeries(G9,false);  ArraySetAsSeries(G10,false); ArraySetAsSeries(G11,false);
   ArraySetAsSeries(VwmaBorder,false); ArraySetAsSeries(EmaLong,false); ArraySetAsSeries(EmaMid,false);
   ArraySetAsSeries(VwapLine,false);   ArraySetAsSeries(EmaSlow,false); ArraySetAsSeries(EmaFast,false);
   ArraySetAsSeries(VwmaLine,false);   ArraySetAsSeries(BuyArrow,false); ArraySetAsSeries(SellArrow,false);
   ArraySetAsSeries(Score,false);      ArraySetAsSeries(Regime,false);
   ArraySetAsSeries(SessVol,false);    ArraySetAsSeries(SessPriceVol,false); ArraySetAsSeries(SessPriceSq,false);

   double aF=2.0/(FastLength+1);
   double aS=2.0/(SlowLength+1);
   double aM=2.0/(MidLength+1);
   double aL=2.0/(LongLength+1);
   int first=(prev_calculated>1) ? prev_calculated-1 : 0;

   for(int i=first; i<rates_total; i++)
     {
      double c=close[i];

      // EMAs, GMMA included
      if(i==0)
        {
         EmaFast[i]=c;
         EmaSlow[i]=c;
         EmaMid[i]=c;
         EmaLong[i]=c;
         for(int g=0; g<12; g++)
            GSet(g,i,c);
        }
      else
        {
         EmaFast[i]=aF*c+(1-aF)*EmaFast[i-1];
         EmaSlow[i]=aS*c+(1-aS)*EmaSlow[i-1];
         EmaMid[i]=aM*c+(1-aM)*EmaMid[i-1];
         EmaLong[i]=aL*c+(1-aL)*EmaLong[i-1];
         for(int g=0; g<12; g++)
           {
            double a=2.0/(GmmaLengths[g]+1);
            GSet(g,i,a*c+(1-a)*GGet(g,i-1));
           }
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
      VwmaBorder[i]=VwmaLine[i];

      // GMMA regime: +-1 when every short EMA is beyond every long EMA, +-2 when the long group also widens
      double sMin=GGet(0,i),sMax=sMin,lMin=GGet(6,i),lMax=lMin;
      for(int g=1; g<6; g++)
        {
         sMin=MathMin(sMin,GGet(g,i));
         sMax=MathMax(sMax,GGet(g,i));
        }
      for(int g=7; g<12; g++)
        {
         lMin=MathMin(lMin,GGet(g,i));
         lMax=MathMax(lMax,GGet(g,i));
        }
      int side=(sMin>lMax) ? 1 : ((sMax<lMin) ? -1 : 0);
      bool widening=(i>=WideningBars) && (lMax-lMin>LongGroupWidth(i-WideningBars));
      Regime[i]=side*(widening ? 2 : 1);

      // Score, -5..+5
      int s=TcSign(EmaFast[i],EmaSlow[i])+TcSign(EmaSlow[i],EmaMid[i])+TcSign(EmaMid[i],EmaLong[i]);
      if(VwapLine[i]!=EMPTY_VALUE)
         s+=TcSign(c,VwapLine[i]);
      if(VwmaLine[i]!=EMPTY_VALUE)
         s+=TcSign(c,VwmaLine[i]);
      Score[i]=s;

      // Arrows only on closed bars, after the long EMA has had time to settle
      BuyArrow[i]=EMPTY_VALUE;
      SellArrow[i]=EMPTY_VALUE;
      if(i>=LongLength && i<rates_total-1 && ArrowMode!=ARROW_NONE)
        {
         bool buy=false,sell=false;
         if(ArrowMode==ARROW_SCORE)
           {
            buy=(Score[i]>=SignalScore && Score[i-1]<SignalScore);
            sell=(Score[i]<=-SignalScore && Score[i-1]>-SignalScore);
           }
         else
           {
            int r=(int)Regime[i];
            bool resumeUp=(c>open[i] && close[i-1]<open[i-1]);
            bool resumeDn=(c<open[i] && close[i-1]>open[i-1]);
            buy=resumeUp && EmaFast[i]>EmaSlow[i] && c>EmaSlow[i] && PulledBack(i,true,open,close) &&
                (RequireWidening ? r==2 : r>0) &&
                (!RequireVwap || (VwapLine[i]!=EMPTY_VALUE && c>VwapLine[i]));
            sell=resumeDn && EmaFast[i]<EmaSlow[i] && c<EmaSlow[i] && PulledBack(i,false,open,close) &&
                 (RequireWidening ? r==-2 : r<0) &&
                 (!RequireVwap || (VwapLine[i]!=EMPTY_VALUE && c<VwapLine[i]));
           }
         double gap=0.5*TcBodyUnit(i,100,open,close);
         if(buy)
            BuyArrow[i]=low[i]-gap;
         if(sell)
            SellArrow[i]=high[i]+gap;
        }
     }

   int last=rates_total-2;
   if(ShowLabel)
      UpdateLabel(last,close);
   else
     {
      ObjectDelete(0,LabelMain);
      ObjectDelete(0,LabelParts);
      ObjectDelete(0,LabelSignal);
      ObjectDelete(0,LabelReason);
     }

   if(prev_calculated>0 && time[last]!=LastAlert && (BuyArrow[last]!=EMPTY_VALUE || SellArrow[last]!=EMPTY_VALUE))
     {
      LastAlert=time[last];
      bool buy=(BuyArrow[last]!=EMPTY_VALUE);
      string msg=StringFormat("%s TrendMA: %s (%s)",Symbol(),buy ? "BUY" : "SELL",Reason(last,buy,close[last]));
      if(AlertPopup)
         Alert(msg);
      if(AlertPush)
         SendNotification(msg);
     }
   return(rates_total);
  }
//+------------------------------------------------------------------+
