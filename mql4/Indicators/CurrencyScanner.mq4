//+------------------------------------------------------------------+
//|                                              CurrencyScanner.mq4 |
//| A panel that ranks the eight major currencies, lists the pairs    |
//| worth opening now, and opens a pair's Mean Renko chart on click.  |
//| A filter for what to look at, not an entry signal.                |
//+------------------------------------------------------------------+
#property strict
#property indicator_chart_window
#property indicator_buffers 0
#include <CurrencyStrength\Market.mqh>

input int    RefreshSeconds = 30;     // Seconds between recomputations
input int    ShortlistSize  = 5;      // Pairs on the shortlist
input int    MinBreadth     = 5;      // Pairs of 7 the strong side must lead today
input double MaxAdrUsed     = 0.7;    // Largest share of the daily range already used
input double MaxCostBrick   = 0.35;   // Largest cost (spread + commission) as a share of the brick
input double BrickAtrFactor = 0.25;   // Suggested brick as a share of the 24-bar H1 ATR
input double CommissionPips = 0.7;    // Commission per round trip, in pips
input string SymbolSuffix   = "";     // Broker suffix of the symbol names, if any
input int    RenkoPeriod    = 63;     // Offline period of the Mean Renko charts opened
input string BuilderName    = "MeanRenkoBuilder"; // Builder put on the M1 chart of a pair opened
input int    PanelX         = 12;     // Panel distance from the left edge
input int    PanelY         = 24;     // Panel distance from the top edge

#define PFX            "CurrencyScanner."
#define PFX_MOVE       "CurrencyScannerMove"  // the grip; its own name so the row-click handler skips it
#define STORE          "CurrencyScannerState" // saved with the chart: mode;corner;x;y
#define EVENT_OPEN     7401   // custom event: open sparam's pair, or the top of the list when empty
#define EVENT_UI       7402   // custom event: sparam min|max|close|corner|move (lparam x, dparam y)
#define MR_EVENT_OPEN  7302   // the builder's "open the offline chart" event
#define ROWS           8
#define OPEN_TIMEOUT   300000
#define MODE_OPEN      0
#define MODE_MIN       1
#define MODE_CLOSED    2

const color C_BG=C'22,27,34',C_EDGE=C'48,54,61',C_TRACK=C'33,38,46',C_TEXT=C'230,237,243',C_DIM=C'125,133,144',
            C_UP=C'63,185,80',C_DOWN=C'248,81,73',C_ACCENT=C'88,166,255',C_BUTTON=C'33,38,45';
const int   W=860,ROW_H=22,TOP=92,H_OPEN=TOP+ROWS*ROW_H+58,W_MIN=600,H_MIN=30,W_TAB=96,H_TAB=22,MARGIN=8;

int        g_mode=MODE_OPEN;
int        g_corner=0;          // 0 top left, 1 top right, 2 bottom right, 3 bottom left, -1 where it was dragged
int        g_px=0,g_py=0;       // dragged position
bool       g_freeRight=false;   // the dragged position counts from the right edge
bool       g_right=false;       // anchored to the right edge for this redraw
int        g_ox=0,g_oy=0;       // top-left corner of the panel for this redraw
int        g_cw=0,g_ch=0;       // chart size at that redraw
bool       g_timer=false;
uint       g_lastTick=0;

CsSettings g_set;
CsFilter   g_filter;
CsPair     g_x[CS_PAIRS];
CsRead     g_r[CS_PAIRS];
bool       g_ok[CS_PAIRS];
double     g_s5[],g_st[];
int        g_b5[],g_bt[];
int        g_ready=0;
int        g_rowPair[ROWS];
uint       g_lastCompute=0;
string     g_note="";
bool       g_foreground=false;

string     g_pendSym="";
long       g_pendFeeder=-1;
uint       g_pendStart=0,g_pendSend=0;

string Sym(const int p) { return(CS_PAIR[p]+SymbolSuffix); }

int OnInit()
  {
   CsDefaults(g_set,BrickAtrFactor);
   g_filter.minBreadth=MinBreadth;
   g_filter.maxAdrUsed=MaxAdrUsed;
   g_filter.maxCostBrick=MaxCostBrick;
   IndicatorShortName("CurrencyScanner");
   // With "chart on foreground" the bars draw over the panel; restored when the panel goes.
   g_foreground=(bool)ChartGetInteger(0,CHART_FOREGROUND);
   ChartSetInteger(0,CHART_FOREGROUND,false);
   for(int p=0; p<CS_PAIRS; p++)
      SymbolSelect(Sym(p),true);
   LoadState();
   g_timer=EventSetTimer(1);
   g_lastCompute=0;
   g_lastTick=0;
   return(INIT_SUCCEEDED);
  }

void OnDeinit(const int reason)
  {
   EventKillTimer();
   ObjectsDeleteAll(0,PFX);
   ObjectsDeleteAll(0,PFX_MOVE);
   // The state stays with the chart through timeframe changes and restarts; removing the panel forgets it.
   if(reason==REASON_REMOVE)
      ObjectDelete(0,STORE);
   ChartSetInteger(0,CHART_FOREGROUND,g_foreground);
   ChartRedraw();
  }

//+------------------------------------------------------------------+
//| Panel state: open, minimized or closed, and where it sits        |
//+------------------------------------------------------------------+
void LoadState()
  {
   g_mode=MODE_OPEN;
   g_corner=0;
   if(ObjectFind(0,STORE)<0)
      return;
   string parts[];
   if(StringSplit(ObjectGetString(0,STORE,OBJPROP_TEXT),';',parts)!=5)
      return;
   g_mode=(int)MathMax(MODE_OPEN,MathMin(MODE_CLOSED,StringToInteger(parts[0])));
   g_corner=(int)MathMax(-1,MathMin(3,StringToInteger(parts[1])));
   g_px=(int)StringToInteger(parts[2]);
   g_py=(int)StringToInteger(parts[3]);
   g_freeRight=(StringToInteger(parts[4])!=0);
  }

void SaveState()
  {
   if(ObjectFind(0,STORE)<0)
     {
      ObjectCreate(0,STORE,OBJ_LABEL,0,0,0);
      ObjectSetInteger(0,STORE,OBJPROP_TIMEFRAMES,OBJ_NO_PERIODS);
      ObjectSetInteger(0,STORE,OBJPROP_HIDDEN,true);
      ObjectSetInteger(0,STORE,OBJPROP_SELECTABLE,false);
     }
   ObjectSetString(0,STORE,OBJPROP_TEXT,StringFormat("%d;%d;%d;%d;%d",g_mode,g_corner,g_px,g_py,g_freeRight ? 1 : 0));
  }

int PanelW() { return(g_mode==MODE_OPEN ? W : (g_mode==MODE_MIN ? W_MIN : W_TAB)); }
int PanelH() { return(g_mode==MODE_OPEN ? H_OPEN : (g_mode==MODE_MIN ? H_MIN : H_TAB)); }

// Where the panel sits for its current size, kept inside the chart. On the right it is anchored
// to the right edge (g_ox is then the gap between the two right edges): the pixel width MT4
// reports includes the price scale, which clips objects, and nothing reports the scale's width.
void Origin()
  {
   int cw=(int)ChartGetInteger(0,CHART_WIDTH_IN_PIXELS);
   int ch=(int)ChartGetInteger(0,CHART_HEIGHT_IN_PIXELS,0);
   g_cw=cw;
   g_ch=ch;
   int w=PanelW(),h=PanelH();
   g_right=(g_corner==1 || g_corner==2 || (g_corner<0 && g_freeRight));
   int x=g_px,y=g_py;
   if(g_corner>=0)
      x=g_right ? MARGIN : PanelX;
   if(g_corner==0 || g_corner==1)
      y=PanelY;
   if(g_corner==2 || g_corner==3)
      y=ch-h-MARGIN;
   g_ox=MathMax(0,MathMin(x,cw-w));
   g_oy=MathMax(0,MathMin(y,ch-h));
  }

// Distance for an object at x inside the panel, from the edge the panel is anchored to.
int DistanceX(const int x) { return(g_right ? g_ox+PanelW()-x : g_ox+x); }

void SetMode(const int mode)
  {
   g_mode=mode;
   SaveState();
   Render();
  }

void NextCorner()
  {
   g_corner=(g_corner<0) ? 0 : (g_corner+1)%4;
   SaveState();
   Render();
  }

// x counts from the left edge, or from the right edge when the panel is anchored there.
void MoveTo(const int x,const int y,const bool fromRight=false)
  {
   g_corner=-1;
   g_freeRight=fromRight;
   g_px=x;
   g_py=y;
   SaveState();
   Render();
  }

int OnCalculate(const int rates_total,const int prev_calculated,const datetime &time[],const double &open[],const double &high[],
                const double &low[],const double &close[],const long &tick_volume[],const long &volume[],const int &spread[])
  {
   // After a timeframe change MT4 can refuse the timer ("cannot set timer"); ticks keep the panel
   // alive and the timer is asked for again until it starts.
   if(!g_timer)
      g_timer=EventSetTimer(1);
   if(GetTickCount()-g_lastTick>=2000)
      Tick();
   return(rates_total);
  }

void OnTimer() { Tick(); }

void Tick()
  {
   g_lastTick=GetTickCount();
   CheckPending();
   uint every=(uint)MathMax(5,RefreshSeconds)*1000;
   if(g_ready<24)
      every=3000;
   if(g_lastCompute==0 || GetTickCount()-g_lastCompute>=every)
     {
      g_lastCompute=GetTickCount();
      Compute();
      Render();
     }
   else
      Status();
  }

//+------------------------------------------------------------------+
//| Data                                                             |
//+------------------------------------------------------------------+
void Compute()
  {
   double m5[],mt[];
   ArrayResize(m5,CS_PAIRS);
   ArrayResize(mt,CS_PAIRS);
   g_ready=0;
   for(int p=0; p<CS_PAIRS; p++)
     {
      string sym=Sym(p);
      ZeroMemory(g_x[p]);
      m5[p]=EMPTY_VALUE;
      mt[p]=EMPTY_VALUE;
      g_ok[p]=CsReadPair(sym,iTime(sym,PERIOD_H1,0),true,g_set,g_x[p],g_r[p]);
      if(!g_ok[p])
        {
         // A symbol without local history downloads once something asks for its rates.
         double rates[][6];
         ArrayCopyRates(rates,sym,PERIOD_H1);
         ArrayCopyRates(rates,sym,PERIOD_D1);
         continue;
        }
      g_ready++;
      m5[p]=g_x[p].move5;
      mt[p]=g_x[p].moveToday;
      g_x[p].costPips=MarketInfo(sym,MODE_SPREAD)*MarketInfo(sym,MODE_POINT)/g_r[p].pip+CommissionPips;
     }
   int used[];
   CsScores(m5,g_s5,g_b5,used);
   CsScores(mt,g_st,g_bt,used);
   for(int p=0; p<CS_PAIRS; p++)
      if(g_ok[p])
         CsJudge(g_x[p],CsBias(p,g_s5,g_st,g_bt,MinBreadth),g_filter);
  }

// Rows of the right side: passing pairs by rank, then pairs with a bias that a filter stopped.
int ListRows(int &rows[],int &passing)
  {
   int idx[];
   ArrayResize(idx,0);
   for(int p=0; p<CS_PAIRS; p++)
      if(g_ok[p] && g_x[p].bias!=0)
        {
         int n=ArraySize(idx);
         ArrayResize(idx,n+1);
         idx[n]=p;
        }
   int n=ArraySize(idx);
   for(int i=1; i<n; i++)
      for(int j=i; j>0 && Before(idx[j],idx[j-1]); j--)
        {
         int t=idx[j];
         idx[j]=idx[j-1];
         idx[j-1]=t;
        }
   ArrayResize(rows,0);
   passing=0;
   for(int k=0; k<n && passing<ShortlistSize; k++)
      if(g_x[idx[k]].pass)
        {
         ArrayResize(rows,passing+1);
         rows[passing++]=idx[k];
        }
   for(int k=0; k<n; k++)
      if(!g_x[idx[k]].pass)
        {
         int m=ArraySize(rows);
         ArrayResize(rows,m+1);
         rows[m]=idx[k];
        }
   return(ArraySize(rows));
  }

bool Before(const int a,const int b)
  {
   if(g_x[a].pass!=g_x[b].pass)
      return(g_x[a].pass);
   return(g_x[a].rank>g_x[b].rank);
  }

//+------------------------------------------------------------------+
//| Drawing                                                          |
//+------------------------------------------------------------------+
void Place(const string name,const int x,const int y)
  {
   ObjectSetInteger(0,name,OBJPROP_CORNER,g_right ? CORNER_RIGHT_UPPER : CORNER_LEFT_UPPER);
   ObjectSetInteger(0,name,OBJPROP_XDISTANCE,DistanceX(x));
   ObjectSetInteger(0,name,OBJPROP_YDISTANCE,g_oy+y);
   ObjectSetInteger(0,name,OBJPROP_SELECTABLE,false);
   ObjectSetInteger(0,name,OBJPROP_HIDDEN,true);
   ObjectSetInteger(0,name,OBJPROP_BACK,false);
  }

void Box(const string id,const int x,const int y,const int w,const int h,const color bg,const color edge)
  {
   string name=PFX+id;
   if(ObjectFind(0,name)<0)
      ObjectCreate(0,name,OBJ_RECTANGLE_LABEL,0,0,0);
   Place(name,x,y);
   ObjectSetInteger(0,name,OBJPROP_XSIZE,MathMax(w,1));
   ObjectSetInteger(0,name,OBJPROP_YSIZE,MathMax(h,1));
   ObjectSetInteger(0,name,OBJPROP_BGCOLOR,bg);
   ObjectSetInteger(0,name,OBJPROP_BORDER_TYPE,BORDER_FLAT);
   ObjectSetInteger(0,name,OBJPROP_COLOR,edge);
  }

void Text(const string id,const int x,const int y,const string text,const color clr,const int size=9,
          const string font="Segoe UI",const ENUM_ANCHOR_POINT anchor=ANCHOR_LEFT_UPPER)
  {
   string name=PFX+id;
   if(ObjectFind(0,name)<0)
      ObjectCreate(0,name,OBJ_LABEL,0,0,0);
   Place(name,x,y);
   ObjectSetInteger(0,name,OBJPROP_ANCHOR,anchor);
   ObjectSetString(0,name,OBJPROP_TEXT,text);
   ObjectSetString(0,name,OBJPROP_FONT,font);
   ObjectSetInteger(0,name,OBJPROP_FONTSIZE,size);
   ObjectSetInteger(0,name,OBJPROP_COLOR,clr);
  }

void Button(const string id,const int x,const int y,const int w,const string text,const string font="Segoe UI",
            const color clr=C'88,166,255',const int h=18)
  {
   string name=PFX+id;
   if(ObjectFind(0,name)<0)
      ObjectCreate(0,name,OBJ_BUTTON,0,0,0);
   Place(name,x,y);
   ObjectSetInteger(0,name,OBJPROP_XSIZE,w);
   ObjectSetInteger(0,name,OBJPROP_YSIZE,h);
   ObjectSetString(0,name,OBJPROP_TEXT,text);
   ObjectSetString(0,name,OBJPROP_FONT,font);
   ObjectSetInteger(0,name,OBJPROP_FONTSIZE,8);
   ObjectSetInteger(0,name,OBJPROP_COLOR,clr);
   ObjectSetInteger(0,name,OBJPROP_BGCOLOR,C_BUTTON);
   ObjectSetInteger(0,name,OBJPROP_BORDER_COLOR,C_EDGE);
   ObjectSetInteger(0,name,OBJPROP_STATE,false);
   ObjectSetInteger(0,name,OBJPROP_ZORDER,10);
  }

// A bar growing left or right from the middle of its track, for a score in daily ATRs.
void Bar(const string id,const int x,const int y,const int w,const double value,const double scale)
  {
   Box(id+".track",x,y+4,w,12,C_TRACK,C_TRACK);
   int half=w/2;
   int len=(scale>0) ? (int)MathRound(MathMin(1.0,MathAbs(value)/scale)*(half-2)) : 0;
   if(value>=0)
      Box(id+".fill",x+half,y+5,len,10,C_UP,C_UP);
   else
      Box(id+".fill",x+half-len,y+5,len,10,C_DOWN,C_DOWN);
   Box(id+".mid",x+half,y+2,1,16,C_DIM,C_DIM);
  }

string Signed(const double v) { return((v>=0 ? "+" : "")+DoubleToString(v,2)); }

void Render()
  {
   // Objects draw in creation order, so the grip is made again after the background.
   ObjectsDeleteAll(0,PFX);
   ObjectsDeleteAll(0,PFX_MOVE);
   Origin();
   ArrayInitialize(g_rowPair,-1);
   int rows[],passing=0,n=0;
   if(g_ready>=24)
      n=ListRows(rows,passing);

   // Hidden markers read by the test harness.
   Text("state",0,0,(g_ready>=24) ? "ready" : "loading",C_BG,1);
   ObjectSetInteger(0,PFX+"state",OBJPROP_TIMEFRAMES,OBJ_NO_PERIODS);
   Text("top",0,0,(passing>0) ? CS_PAIR[rows[0]] : "",C_BG,1);
   ObjectSetInteger(0,PFX+"top",OBJPROP_TIMEFRAMES,OBJ_NO_PERIODS);

   if(g_mode==MODE_CLOSED)
      RenderTab(passing);
   else
      if(g_mode==MODE_MIN)
         RenderStrip(rows,passing);
      else
         RenderOpen(rows,n,passing);
   MoveHandle();
   ChartRedraw();
  }

// Minimize or expand, corner, close: right to left along the top edge, with the move grip before
// them. Buttons draw only ANSI text, so the icons are small boxes; a click on one reaches the
// handler with the button's name as its prefix.
int Controls(const int w,const int y)
  {
   int x=w-10-22;
   Button("btn.close",x,y,22,"x","Segoe UI",C_DIM);
   ObjectSetString(0,PFX+"btn.close",OBJPROP_TOOLTIP,"Close to a small tab");
   x-=24;
   Button("btn.corner",x,y,22,"","Segoe UI",C_DIM);
   ObjectSetString(0,PFX+"btn.corner",OBJPROP_TOOLTIP,"Move to the next corner");
   int next=(g_corner<0) ? 0 : (g_corner+1)%4;
   Box("btn.corner.frame",x+5,y+4,12,10,C_BUTTON,C_DIM);
   Box("btn.corner.spot",x+5+((next==1 || next==2) ? 6 : 0),y+4+((next>=2) ? 5 : 0),6,5,C_DIM,C_DIM);
   x-=24;
   if(g_mode==MODE_OPEN)
     {
      Button("btn.min",x,y,22,"","Segoe UI",C_DIM);
      ObjectSetString(0,PFX+"btn.min",OBJPROP_TOOLTIP,"Minimize to one line");
      Box("btn.min.bar",x+6,y+12,10,2,C_DIM,C_DIM);
     }
   else
     {
      Button("btn.max",x,y,22,"","Segoe UI",C_DIM);
      ObjectSetString(0,PFX+"btn.max",OBJPROP_TOOLTIP,"Expand the panel");
      Box("btn.max.frame",x+6,y+4,10,10,C_BUTTON,C_DIM);
     }
   return(x-26);
  }

// Centre of the grip, just left of the three buttons that Controls draws.
int GripX() { return(PanelW()-10-22-24-24-14); }
int GripY() { return((g_mode==MODE_OPEN) ? 19 : 15); }

// A selected label can be dragged by its anchor point; OnChartEvent moves the panel where it is dropped.
void MoveHandle()
  {
   string name=PFX_MOVE;
   if(g_mode==MODE_CLOSED)
     {
      ObjectDelete(0,name);
      return;
     }
   int x=GripX(),y=GripY();
   if(ObjectFind(0,name)<0)
      ObjectCreate(0,name,OBJ_LABEL,0,0,0);
   ObjectSetInteger(0,name,OBJPROP_CORNER,g_right ? CORNER_RIGHT_UPPER : CORNER_LEFT_UPPER);
   ObjectSetInteger(0,name,OBJPROP_XDISTANCE,DistanceX(x));
   ObjectSetInteger(0,name,OBJPROP_YDISTANCE,g_oy+y);
   ObjectSetInteger(0,name,OBJPROP_ANCHOR,ANCHOR_CENTER);
   ObjectSetString(0,name,OBJPROP_TEXT,":::");
   ObjectSetString(0,name,OBJPROP_FONT,"Segoe UI Semibold");
   ObjectSetInteger(0,name,OBJPROP_FONTSIZE,10);
   ObjectSetInteger(0,name,OBJPROP_COLOR,C_DIM);
   ObjectSetString(0,name,OBJPROP_TOOLTIP,"Drag to move the panel");
   ObjectSetInteger(0,name,OBJPROP_HIDDEN,true);
   ObjectSetInteger(0,name,OBJPROP_BACK,false);
   ObjectSetInteger(0,name,OBJPROP_SELECTABLE,true);
   ObjectSetInteger(0,name,OBJPROP_SELECTED,true);
   ObjectSetInteger(0,name,OBJPROP_ZORDER,20);
  }

void RenderTab(const int passing)
  {
   string text=(g_ready<24) ? "Scanner ..." : ((passing>0) ? StringFormat("Scanner  %d",passing) : "Scanner");
   Button("btn.tab",0,0,W_TAB,text,"Segoe UI Semibold",(passing>0) ? C_UP : C_ACCENT,H_TAB);
   ObjectSetString(0,PFX+"btn.tab",OBJPROP_TOOLTIP,"Open the currency scanner");
  }

// One line: the best pairs that pass, each clickable like the shortlist rows.
void RenderStrip(const int &rows[],const int passing)
  {
   Box("bg",0,0,W_MIN,H_MIN,C_BG,C_EDGE);
   Text("title",12,7,"SCANNER",C_TEXT,9,"Segoe UI Semibold");
   int right=Controls(W_MIN,6);
   int x=86;
   if(g_ready<24)
      Text("none",x,8,StringFormat("loading history %d/28",g_ready),C_DIM,8);
   else
      if(passing==0)
         Text("none",x,8,"no pair passes now",C_DIM,8);
   for(int k=0; k<passing && k<4 && x+110<right; k++)
     {
      int p=rows[k];
      string id="r"+IntegerToString(k);
      Text(id+".pair",x,7,CS_PAIR[p],C_TEXT,9,"Segoe UI Semibold");
      Text(id+".side",x+54,7,g_x[p].bias>0 ? "BUY" : "SELL",g_x[p].bias>0 ? C_UP : C_DOWN,9,"Segoe UI Semibold");
      g_rowPair[k]=p;
      x+=112;
     }
  }

void RenderOpen(const int &rows[],const int n,const int passing)
  {
   Box("bg",0,0,W,H_OPEN,C_BG,C_EDGE);
   Text("title",16,12,"CURRENCY SCANNER",C_TEXT,11,"Segoe UI Semibold");
   Text("hint",16,34,"Strong against weak, room left to move, cheap to trade",C_DIM,8);
   Controls(W,10);

   if(g_ready<24)
     {
      Text("loading",16,TOP,StringFormat("Loading history: %d of 28 pairs ready...",g_ready),C_TEXT,10);
      Status();
      return;
     }

   // Left: the eight currencies, strongest over five days first.
   int order[CS_CURRENCIES];
   ArrayInitialize(order,0);
   for(int c=0; c<CS_CURRENCIES; c++)
      order[c]=c;
   for(int i=1; i<CS_CURRENCIES; i++)
      for(int j=i; j>0 && g_s5[order[j]]>g_s5[order[j-1]]; j--)
        {
         int t=order[j];
         order[j]=order[j-1];
         order[j-1]=t;
        }
   double scale5=0,scaleT=0;
   for(int c=0; c<CS_CURRENCIES; c++)
     {
      scale5=MathMax(scale5,MathAbs(g_s5[c]));
      scaleT=MathMax(scaleT,MathAbs(g_st[c]));
     }
   Text("lh",16,60,"STRENGTH",C_DIM,8,"Segoe UI Semibold");
   Text("lh5",62,74,"5 days (daily ATRs)",C_DIM,8);
   Text("lht",222,74,"Today",C_DIM,8);
   Text("lhb",352,74,"Up in",C_DIM,8);
   for(int k=0; k<CS_CURRENCIES; k++)
     {
      int c=order[k],y=TOP+k*ROW_H;
      string id="c"+IntegerToString(k);
      Text(id+".n",16,y+2,CS_CCY[c],C_TEXT,9,"Segoe UI Semibold");
      Bar(id+".b5",62,y,104,g_s5[c],scale5);
      Text(id+".v5",172,y+2,Signed(g_s5[c]),g_s5[c]>=0 ? C_UP : C_DOWN,8);
      Bar(id+".bt",222,y,84,g_st[c],scaleT);
      Text(id+".vt",312,y+2,Signed(g_st[c]),g_st[c]>=0 ? C_UP : C_DOWN,8);
      int b=g_bt[c];
      color bc=(b>=MinBreadth) ? C_UP : ((b<=CS_PEERS-MinBreadth) ? C_DOWN : C_DIM);
      Text(id+".br",352,y+2,StringFormat("%d of 7",b),bc,9);
     }
   Box("split",404,60,1,ROWS*ROW_H+32,C_EDGE,C_EDGE);

   // Right: the shortlist, then the pairs with a bias that a filter stopped.
   Text("rh",422,60,"SHORTLIST",C_DIM,8,"Segoe UI Semibold");
   Text("rhr",W-16,60,"ranked by efficiency x ATR ratio",C_DIM,8,"Segoe UI",ANCHOR_RIGHT_UPPER);
   string heads[8]= {"Pair","Side","Effic.","ATR x","Range","Cost","Brick",""};
   int cols[8]= {422,494,544,596,646,700,752,800};
   for(int k=0; k<7; k++)
      Text("rc"+IntegerToString(k),cols[k],74,heads[k],C_DIM,8);
   int line=0;
   if(passing==0)
      Text("none",422,TOP+2,(n==0) ? "No pair has a bias now: strong and weak disagree between 5 days and today." : "No pair passes the filters now.",C_DIM,8);
   for(int k=0; k<n && line<ROWS; k++)
     {
      if(k==passing && passing>0 && line<ROWS-1)
        {
         Text("sep",422,TOP+line*ROW_H+6,"Bias, but filtered out",C_DIM,7);
         line++;
        }
      if(k==0 && passing==0)
         line++;
      if(line>=ROWS)
         break;
      int p=rows[k],y=TOP+line*ROW_H;
      bool pass=g_x[p].pass;
      color fg=pass ? C_TEXT : C_DIM;
      string id="r"+IntegerToString(line);
      Text(id+".pair",cols[0],y+2,CS_PAIR[p],fg,9,pass ? "Segoe UI Semibold" : "Segoe UI");
      Text(id+".side",cols[1],y+2,g_x[p].bias>0 ? "BUY" : "SELL",g_x[p].bias>0 ? C_UP : C_DOWN,9,"Segoe UI Semibold");
      Text(id+".eff",cols[2],y+2,DoubleToString(g_x[p].efficiency,2),fg,9);
      Text(id+".atr",cols[3],y+2,DoubleToString(g_x[p].atrRatio,2),fg,9);
      Text(id+".adr",cols[4],y+2,StringFormat("%.0f%%",g_x[p].adrUsed*100),(g_x[p].adrUsed>MaxAdrUsed) ? C_DOWN : fg,9);
      double cost=(g_x[p].brickPips>0) ? g_x[p].costPips/g_x[p].brickPips : 0;
      Text(id+".cost",cols[5],y+2,StringFormat("%.0f%%",cost*100),(cost>MaxCostBrick) ? C_DOWN : fg,9);
      Text(id+".brick",cols[6],y+2,DoubleToString(g_x[p].brickPips,1),fg,9);
      if(pass)
        {
         Button(id+".open",cols[7],y+1,44,"Open");
         g_rowPair[line]=p;
        }
      else
         Text(id+".why",cols[7],y+2,g_x[p].why,C_DOWN,8);
      line++;
     }

   int fy=TOP+ROWS*ROW_H+8;
   Box("foot",16,fy-4,W-32,1,C_EDGE,C_EDGE);
   // MT4 cuts a label's text at 63 characters, so each line is its own label.
   Text("f1",16,fy+4,StringFormat("Bias: 5 days and today agree, strong side up in %d+ of 7",MinBreadth),C_DIM,8);
   Text("f2",422,fy+4,StringFormat("Filters: range used <= %.0f%% of ADR, cost <= %.0f%% of brick",MaxAdrUsed*100,MaxCostBrick*100),C_DIM,8);
   Text("f3",16,fy+20,StringFormat("Open builds the pair's Mean Renko chart (M%d)",RenkoPeriod),C_DIM,8);
   Text("f4",422,fy+20,"A filter for what to look at, not an entry signal",C_DIM,8);
   Status();
  }

void Status()
  {
   if(g_mode!=MODE_OPEN)
      return;
   string s;
   if(g_ready<24)
      s="waiting for history";
   else
     {
      int left=(int)MathMax(0,MathMax(5,RefreshSeconds)-(int)((GetTickCount()-g_lastCompute)/1000));
      s=StringFormat("%s server  |  next update in %ds",TimeToString(TimeCurrent(),TIME_MINUTES),left);
     }
   Text("status",W-120,14,s,C_DIM,8,"Segoe UI",ANCHOR_RIGHT_UPPER);
   Text("note",W-16,34,g_note,C_ACCENT,8,"Segoe UI",ANCHOR_RIGHT_UPPER);
   ChartRedraw();
  }

//+------------------------------------------------------------------+
//| Opening a pair's Mean Renko chart                                |
//+------------------------------------------------------------------+
long FindOffline(const string sym)
  {
   for(long id=ChartFirst(); id>=0; id=ChartNext(id))
      if(ChartSymbol(id)==sym && ChartPeriod(id)==RenkoPeriod)
         return(id);
   return(-1);
  }

// A chart of the pair that already runs a builder for RenkoPeriod.
long FindFeeder(const string sym)
  {
   string tag=StringFormat(",M%d",RenkoPeriod);
   for(long id=ChartFirst(); id>=0; id=ChartNext(id))
     {
      if(ChartSymbol(id)!=sym || ChartPeriod(id)==RenkoPeriod)
         continue;
      int windows=(int)ChartGetInteger(id,CHART_WINDOWS_TOTAL);
      for(int w=0; w<windows; w++)
         for(int i=ChartIndicatorsTotal(id,w)-1; i>=0; i--)
           {
            string name=ChartIndicatorName(id,w,i);
            if(StringFind(name,"MeanRenkoBuilder")==0 && StringFind(name,tag)>0)
               return(id);
           }
     }
   return(-1);
  }

// An M1 chart in the scanner chart's colours with the builder below it.
bool WriteTemplate(const string sym,const double brickPips)
  {
   int f=FileOpen("CurrencyScanner.tpl",FILE_WRITE|FILE_TXT|FILE_ANSI);
   if(f<0)
      return(false);
   string t="<chart>\r\nsymbol="+sym+"\r\nperiod=1\r\nleftpos=0\r\ndigits="+IntegerToString((int)MarketInfo(sym,MODE_DIGITS))+
            "\r\nscale=4\r\ngraph=1\r\nfore=0\r\ngrid=0\r\nvolume=0\r\nscroll=1\r\nshift=1\r\nohlc=1\r\naskline=0\r\ndays=0\r\ndescriptions=0\r\n"+
            "shift_size=20\r\nfixed_pos=0\r\n";
   t+=StringFormat("background_color=%d\r\nforeground_color=%d\r\nbarup_color=%d\r\nbardown_color=%d\r\nbullcandle_color=%d\r\nbearcandle_color=%d\r\n",
                   ChartGetInteger(0,CHART_COLOR_BACKGROUND),ChartGetInteger(0,CHART_COLOR_FOREGROUND),ChartGetInteger(0,CHART_COLOR_CHART_UP),
                   ChartGetInteger(0,CHART_COLOR_CHART_DOWN),ChartGetInteger(0,CHART_COLOR_CANDLE_BULL),ChartGetInteger(0,CHART_COLOR_CANDLE_BEAR));
   t+=StringFormat("chartline_color=%d\r\nvolumes_color=%d\r\ngrid_color=%d\r\naskline_color=%d\r\nstops_color=%d\r\n\r\n",
                   ChartGetInteger(0,CHART_COLOR_CHART_LINE),ChartGetInteger(0,CHART_COLOR_VOLUME),ChartGetInteger(0,CHART_COLOR_GRID),
                   ChartGetInteger(0,CHART_COLOR_ASK),ChartGetInteger(0,CHART_COLOR_STOP_LEVEL));
   t+="<window>\r\nheight=100\r\n<indicator>\r\nname=main\r\n</indicator>\r\n</window>\r\n\r\n";
   t+="<window>\r\nheight=12\r\nfixed_height=28\r\n<indicator>\r\nname=Custom Indicator\r\n<expert>\r\nname="+BuilderName+
      "\r\nflags=275\r\nwindow_num=1\r\n<inputs>\r\nBrickSize="+DoubleToString(brickPips,1)+"\r\nBrickUnit=0\r\nOfflinePeriod="+IntegerToString(RenkoPeriod)+
      "\r\nMaxBricks=1000\r\nStartTimeframe=10080\r\nVolumeMode=0\r\nCandleMode=true\r\nRefreshMs=1000\r\n</inputs>\r\n</expert>\r\n"+
      "min=0.00000000\r\nmax=1.00000000\r\nperiod_flags=0\r\nshow_data=1\r\n</indicator>\r\n</window>\r\n</chart>\r\n";
   FileWriteString(f,t);
   FileClose(f);
   return(true);
  }

void OpenPair(const int p)
  {
   string sym=Sym(p);
   long id=FindOffline(sym);
   if(id>=0)
     {
      ChartSetInteger(id,CHART_BRING_TO_TOP,true);
      g_note=CS_PAIR[p]+" renko is open";
      Status();
      return;
     }
   long feeder=FindFeeder(sym);
   if(feeder<0)
     {
      if(!WriteTemplate(sym,g_x[p].brickPips))
        {
         g_note="cannot write the template (error "+IntegerToString(GetLastError())+")";
         Status();
         return;
        }
      feeder=ChartOpen(sym,PERIOD_M1);
      if(feeder<=0 || !ChartApplyTemplate(feeder,"\\Files\\CurrencyScanner.tpl"))
        {
         g_note="cannot open "+sym+" M1 (error "+IntegerToString(GetLastError())+")";
         Status();
         return;
        }
     }
   PrintFormat("CurrencyScanner: opening %s M%d, brick %.1f pips.",sym,RenkoPeriod,g_x[p].brickPips);
   g_pendSym=sym;
   g_pendFeeder=feeder;
   g_pendStart=GetTickCount();
   g_pendSend=0;
   g_note="building "+CS_PAIR[p]+" renko...";
   Status();
  }

// The builder opens the offline chart only once it is live, so the request repeats until it shows.
void CheckPending()
  {
   if(g_pendSym=="")
      return;
   long id=FindOffline(g_pendSym);
   if(id>=0)
     {
      ChartSetInteger(id,CHART_BRING_TO_TOP,true);
      g_note=g_pendSym+" renko is open";
      g_pendSym="";
      return;
     }
   if(GetTickCount()-g_pendStart>OPEN_TIMEOUT)
     {
      g_note=g_pendSym+": builder still loading, use its Open chart";
      g_pendSym="";
      return;
     }
   if(GetTickCount()-g_pendSend>=2000)
     {
      g_pendSend=GetTickCount();
      EventChartCustom(g_pendFeeder,MR_EVENT_OPEN,0,0,"");
     }
  }

void OnChartEvent(const int id,const long &lparam,const double &dparam,const string &sparam)
  {
   // Row objects are named r<row>.<column>; the pair name and the Open button both open the pair.
   ushort digit=(StringLen(sparam)>StringLen(PFX)+1) ? StringGetCharacter(sparam,StringLen(PFX)+1) : 0;
   if(id==CHARTEVENT_OBJECT_CLICK && StringFind(sparam,PFX+"r")==0 && digit>='0' && digit<='9')
     {
      ObjectSetInteger(0,sparam,OBJPROP_STATE,false);
      int row=(int)StringToInteger(StringSubstr(sparam,StringLen(PFX)+1));
      if(row>=0 && row<ROWS && g_rowPair[row]>=0)
         OpenPair(g_rowPair[row]);
      return;
     }
   if(id==CHARTEVENT_CUSTOM+EVENT_OPEN)
     {
      int pick=(sparam=="") ? g_rowPair[0] : -1;
      for(int p=0; p<CS_PAIRS && pick<0; p++)
         if(CS_PAIR[p]==sparam && g_ok[p])
            pick=p;
      if(pick<0 && sparam=="")
        {
         int rows[],passing=0;
         if(ListRows(rows,passing)>0)
            pick=rows[0];
        }
      if(pick>=0)
         OpenPair(pick);
      return;
     }
   if(id==CHARTEVENT_OBJECT_CLICK && StringFind(sparam,PFX+"btn.")==0)
     {
      if(ObjectGetInteger(0,sparam,OBJPROP_TYPE)==OBJ_BUTTON)
         ObjectSetInteger(0,sparam,OBJPROP_STATE,false);
      string b=StringSubstr(sparam,StringLen(PFX)+4);
      if(StringFind(b,"min")==0)
         SetMode(MODE_MIN);
      if(StringFind(b,"max")==0 || b=="tab")
         SetMode(MODE_OPEN);
      if(b=="close")
         SetMode(MODE_CLOSED);
      if(StringFind(b,"corner")==0)
         NextCorner();
      return;
     }
   if(id==CHARTEVENT_OBJECT_DRAG && sparam==PFX_MOVE)
     {
      // The grip keeps the panel's anchoring while dragged, so its distance converts back the same way.
      int gx=(int)ObjectGetInteger(0,PFX_MOVE,OBJPROP_XDISTANCE),gy=(int)ObjectGetInteger(0,PFX_MOVE,OBJPROP_YDISTANCE);
      if(g_right)
         MoveTo(gx-(PanelW()-GripX()),gy-GripY(),true);
      else
         MoveTo(gx-GripX(),gy-GripY());
      return;
     }
   // Scrolling and zooming fire this event too; only a new window size moves the panel.
   if(id==CHARTEVENT_CHART_CHANGE)
     {
      int cw=(int)ChartGetInteger(0,CHART_WIDTH_IN_PIXELS),ch=(int)ChartGetInteger(0,CHART_HEIGHT_IN_PIXELS,0);
      if(cw!=g_cw || ch!=g_ch)
         Render();
      return;
     }
   if(id==CHARTEVENT_CUSTOM+EVENT_UI)
     {
      if(sparam=="min")
         SetMode(MODE_MIN);
      if(sparam=="max")
         SetMode(MODE_OPEN);
      if(sparam=="close")
         SetMode(MODE_CLOSED);
      if(sparam=="corner")
         NextCorner();
      if(sparam=="move")
         MoveTo((int)lparam,(int)dparam);
      if(sparam=="moveright")
         MoveTo((int)lparam,(int)dparam,true);
     }
  }
//+------------------------------------------------------------------+
