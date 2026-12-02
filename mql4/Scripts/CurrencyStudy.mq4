//+------------------------------------------------------------------+
//|                                                CurrencyStudy.mq4 |
//| Does the currency-strength filter help intraday? At each decision |
//| hour it reads the 28 pairs as the CurrencyScanner panel does, then |
//| measures the next hours: how far and how cleanly the selected     |
//| pairs moved (activity), and whether the bias called the side.     |
//| Writes MQL4\Files\CurrencyStudy*.                                |
//+------------------------------------------------------------------+
#property strict
#property script_show_inputs
#include <CurrencyStrength\Market.mqh>

input string DecisionHours    = "10,15"; // Decision hours, server time (London and New York opens)
input int    HorizonHours     = 4;      // Hours measured after each decision
input int    ShortlistSize    = 5;      // Pairs on the shortlist
input int    MinBreadth       = 5;      // Pairs of 7 the strong side must lead today
input double MaxAdrUsed       = 0.7;    // Largest share of the daily range already used
input double MaxCostBrick     = 0.35;   // Largest cost as a share of the suggested brick
input double BrickAtrFactor   = 0.25;   // Suggested brick as a share of the H1 ATR
input double CostScale        = 1.0;    // Multiplies the cost table
input int    MinH1Bars        = 1500;   // H1 bars each pair needs before the study starts
input bool   CloseTerminalWhenDone = false; // For unattended runs: close the terminal so it saves the history it downloaded

#define VARIANTS 4

int out=-1,rows=-1,sum=-1;
CsSettings settings;
CsFilter   filter;

void Line(const string s) { if(out>=0) FileWriteString(out,s+"\r\n"); }

// Spread plus commission per trade, in pips, typical of a raw-spread account in London and New
// York hours. An assumption: the terminal keeps no spread history.
double TypicalCost(const string pair)
  {
   string low="EURUSD:0.5,USDJPY:0.6,GBPUSD:0.8,AUDUSD:0.7,NZDUSD:0.9,USDCAD:0.9,USDCHF:0.9,EURGBP:0.9,EURJPY:0.9,"+
              "AUDJPY:1.0,EURCHF:1.2,AUDCAD:1.3,NZDJPY:1.3,CADJPY:1.4,AUDCHF:1.4,GBPJPY:1.5,EURAUD:1.5,AUDNZD:1.5,"+
              "CADCHF:1.5,EURCAD:1.6,NZDCHF:1.6,NZDCAD:1.6,CHFJPY:1.8,GBPCHF:1.8,GBPAUD:2.0,EURNZD:2.2,GBPCAD:2.2,GBPNZD:2.8";
   int at=StringFind(low,pair+":");
   if(at<0)
      return(2.0*CostScale);
   int end=StringFind(low,",",at);
   string value=(end<0) ? StringSubstr(low,at+7) : StringSubstr(low,at+7,end-at-7);
   return(StringToDouble(value)*CostScale);
  }

// Waits for the connection, then for H1 and D1 history of every pair. A symbol without local
// history only downloads once a chart asks for it, so after 20 s the missing ones get a temporary
// chart, closed again at the end.
bool LoadHistory()
  {
   for(int i=0; i<60 && !IsConnected() && !IsStopped(); i++)
      Sleep(1000);
   long opened[];
   ArrayResize(opened,0);
   int steady=0;
   for(int i=0; i<420 && steady<5 && !IsStopped(); i++)
     {
      int missing=0;
      for(int p=0; p<CS_PAIRS; p++)
        {
         SymbolSelect(CS_PAIR[p],true);
         if(iBars(CS_PAIR[p],PERIOD_H1)>=MinH1Bars && iBars(CS_PAIR[p],PERIOD_D1)>=settings.adrDays+30)
            continue;
         missing++;
         double rates[][6];
         ArrayCopyRates(rates,CS_PAIR[p],PERIOD_H1);
         ArrayCopyRates(rates,CS_PAIR[p],PERIOD_D1);
         if(i==20)
            for(int tf=0; tf<2; tf++)
              {
               long id=ChartOpen(CS_PAIR[p],tf==0 ? PERIOD_H1 : PERIOD_D1);
               if(id>0)
                 {
                  int n=ArraySize(opened);
                  ArrayResize(opened,n+1);
                  opened[n]=id;
                 }
              }
        }
      steady=(missing==0) ? steady+1 : 0;
      Sleep(1000);
     }
   for(int k=0; k<ArraySize(opened); k++)
      ChartClose(opened[k]);
   int sundays=0;
   for(int k=1; k<=200; k++)
      if(TimeDayOfWeek(iTime("EURUSD",PERIOD_D1,k))==0)
         sundays++;
   Line(StringFormat("  Sunday daily bars in the last 200 days: %d (0 means the server keeps New York close days)",sundays));
   for(int p=0; p<CS_PAIRS; p++)
      Line(StringFormat("  %s H1 %d bars from %s, D1 %d bars",CS_PAIR[p],iBars(CS_PAIR[p],PERIOD_H1),
                        TimeToString(iTime(CS_PAIR[p],PERIOD_H1,iBars(CS_PAIR[p],PERIOD_H1)-1)),iBars(CS_PAIR[p],PERIOD_D1)));
   return(steady>=5);
  }

struct Outcome
  {
   bool              has;
   double            pips,atrUnits,efficiency;
   double            measure[3]; // range in recent H1 ATRs, range in the pair's normal H1 ATR, range per unit of cost
  };

#define MEASURES 3
string MEASURE_NAME[MEASURES]= {"range in recent H1 ATRs (14 bars)","range in the pair's normal H1 ATR (120 bars)","range per unit of cost"};

// Top pairs against all pairs at each decision; t over the per-decision differences.
struct Lift
  {
   int               decisions,wins;
   double            top,all,diff,diffSq;
  };

void AddLift(Lift &l,const double top,const double all)
  {
   l.decisions++;
   l.top+=top;
   l.all+=all;
   l.diff+=top-all;
   l.diffSq+=(top-all)*(top-all);
   // Two rankings that pick the same pairs in another order give sums apart only by rounding.
   if(top>all+1e-9)
      l.wins++;
  }

double LiftT(const Lift &l)
  {
   if(l.decisions<2)
      return(0);
   double m=l.diff/l.decisions;
   double sd=MathSqrt(MathMax(0,(l.diffSq-l.decisions*m*m)/(l.decisions-1)));
   return((sd>0) ? m/sd*MathSqrt(l.decisions) : 0);
  }

// From the decision price to the close HorizonHours later, with no missing bar in between.
void Future(const string sym,const datetime decision,const CsRead &r,const double costPips,Outcome &o)
  {
   o.has=false;
   int h1=iBarShift(sym,PERIOD_H1,decision-3600,true);
   int hf=iBarShift(sym,PERIOD_H1,decision+(HorizonHours-1)*3600,true);
   if(h1<0 || hf<0 || h1-hf!=HorizonHours)
      return;
   double hi=r.price,lo=r.price,path=0,prev=r.price;
   for(int k=h1-1; k>=hf; k--)
     {
      hi=MathMax(hi,iHigh(sym,PERIOD_H1,k));
      lo=MathMin(lo,iLow(sym,PERIOD_H1,k));
      path+=MathAbs(iClose(sym,PERIOD_H1,k)-prev);
      prev=iClose(sym,PERIOD_H1,k);
     }
   double net=prev-r.price;
   o.has=true;
   o.pips=net/r.pip;
   o.atrUnits=o.pips/r.atrH1;
   double range=(hi-lo)/r.pip;
   o.measure[0]=range/r.atrH1;
   o.measure[1]=(r.atrLong>0) ? range/r.atrLong : 0;
   o.measure[2]=(costPips>0) ? range/costPips : 0;
   o.efficiency=(path>0) ? MathAbs(net)/path : 0;
  }

struct Series
  {
   int               decisions,trades,hits;
   double            sumAtr,sumGross,sumNet,sumMean,sumMeanSq;
  };

void AddDecision(Series &s,const double &atr[],const double &gross[],const double &net[],const int n)
  {
   if(n==0)
      return;
   double mean=0;
   for(int k=0; k<n; k++)
     {
      mean+=atr[k];
      s.sumAtr+=atr[k];
      s.sumGross+=gross[k];
      s.sumNet+=net[k];
      if(gross[k]>0)
         s.hits++;
     }
   mean/=n;
   s.decisions++;
   s.trades+=n;
   s.sumMean+=mean;
   s.sumMeanSq+=mean*mean;
  }

// t over the per-decision means: pairs at one decision move together, so each decision counts once.
double SeriesT(const Series &s)
  {
   if(s.decisions<2)
      return(0);
   double m=s.sumMean/s.decisions;
   double sd=MathSqrt(MathMax(0,(s.sumMeanSq-s.decisions*m*m)/(s.decisions-1)));
   return((sd>0) ? m/sd*MathSqrt(s.decisions) : 0);
  }

// Activity rankings compared on the same decisions: the panel's ATR ratio, and the ratio against
// the same clock hours on 10 and 20 earlier days. Groups split the decisions by session.
#define RANKINGS 3
#define GROUPS   4
// No commas: the names are keys of the summary CSV.
string RANK_NAME[RANKINGS]= {"ATR ratio vs 120 bars","ATR ratio vs same hours 10 days","ATR ratio vs same hours 20 days"};
string GROUP_NAME[GROUPS]= {"all decisions","Asia (before 09)","London (09-14)","New York (15 on)"};
int    SESSION_DAYS[RANKINGS]= {0,10,20};

int Group(const datetime decision)
  {
   int h=TimeHour(decision);
   return(h<9 ? 1 : (h<15 ? 2 : 3));
  }

void SortBy(int &idx[],const int n,const double &key[])
  {
   for(int i=1; i<n; i++)
      for(int j=i; j>0 && key[idx[j]]>key[idx[j-1]]; j--)
        {
         int t=idx[j];
         idx[j]=idx[j-1];
         idx[j-1]=t;
        }
  }

void SortByRank(int &idx[],const int n,const CsPair &x[])
  {
   for(int i=1; i<n; i++)
      for(int j=i; j>0 && x[idx[j]].rank>x[idx[j-1]].rank; j--)
        {
         int t=idx[j];
         idx[j]=idx[j-1];
         idx[j-1]=t;
        }
  }

void OnStart()
  {
   CsDefaults(settings,BrickAtrFactor);
   filter.minBreadth=MinBreadth;
   filter.maxAdrUsed=MaxAdrUsed;
   filter.maxCostBrick=MaxCostBrick;

   out=FileOpen("CurrencyStudy.txt",FILE_WRITE|FILE_TXT|FILE_ANSI);
   rows=FileOpen("CurrencyStudy_rows.csv",FILE_WRITE|FILE_TXT|FILE_ANSI);
   sum=FileOpen("CurrencyStudy_summary.csv",FILE_WRITE|FILE_TXT|FILE_ANSI);
   Line(StringFormat("CurrencyStudy: decisions at %s server time, horizon %d h, shortlist %d, breadth %d, range used <= %.0f%%, cost <= %.0f%% of brick, brick %.2f x H1 ATR, cost x%.2f",
                     DecisionHours,HorizonHours,ShortlistSize,MinBreadth,MaxAdrUsed*100,MaxCostBrick*100,BrickAtrFactor,CostScale));
   Line("History:");
   if(!LoadHistory())
      Line("  warning: some pairs still lack history after 420 s");
   FileWriteString(rows,StringFormat("# horizon=%d shortlist=%d breadth=%d maxAdrUsed=%.4f maxCostBrick=%.4f\r\n",HorizonHours,ShortlistSize,MinBreadth,MaxAdrUsed,MaxCostBrick));
   FileWriteString(rows,"decision,pair,price,c5,dayOpen,atrD1,atrH1,pip,efficiency,atrRatio,adrUsed,brickPips,costPips,move5,moveToday,bias,pass,rank,fwdPips,fwdEfficiency,atrLong,fwdRange,fwdRangeLong,fwdRangeCost,atrSession10,atrSession20\r\n");
   FileWriteString(sum,"name,decisions,trades,hits,meanAtr,grossPips,netPips,t\r\n");

   string hours[];
   int nh=StringSplit(DecisionHours,',',hours);
   string names[VARIANTS]= {"5-day strength gap","today's strength gap","both agree + breadth (bias)","shortlist: bias + filters + top by activity"};
   Series v[VARIANTS];
   ZeroMemory(v);
   Lift lift[MEASURES+1];
   ZeroMemory(lift);
   // [ranking][group][measure], and each same-hours ranking's top against the panel ranking's top.
   Lift rl[RANKINGS][GROUPS][MEASURES+1];
   Lift vs[RANKINGS][GROUPS][MEASURES+1];
   ZeroMemory(rl);
   ZeroMemory(vs);
   int decisions=0,skipped=0,noSession=0;
   datetime first=0,last=0;

   string master="EURUSD";
   for(int s=iBars(master,PERIOD_H1)-1; s>=HorizonHours+1 && !IsStopped(); s--)
     {
      datetime decision=iTime(master,PERIOD_H1,s)+3600;
      int dow=TimeDayOfWeek(decision);
      if(dow<1 || dow>5)
         continue;
      bool wanted=false;
      for(int k=0; k<nh && !wanted; k++)
         wanted=(TimeHour(decision)==(int)StringToInteger(hours[k]));
      if(!wanted)
         continue;

      CsPair x[CS_PAIRS];
      CsRead r[CS_PAIRS];
      Outcome o[CS_PAIRS];
      ZeroMemory(o);
      double ses[RANKINGS][CS_PAIRS];
      ArrayInitialize(ses,EMPTY_VALUE);
      double m5[],mt[];
      ArrayResize(m5,CS_PAIRS);
      ArrayResize(mt,CS_PAIRS);
      int ok=0;
      for(int p=0; p<CS_PAIRS; p++)
        {
         ZeroMemory(x[p]);
         o[p].has=false;
         m5[p]=EMPTY_VALUE;
         mt[p]=EMPTY_VALUE;
         if(!CsReadPair(CS_PAIR[p],decision,false,settings,x[p],r[p]))
            continue;
         ok++;
         int h1=iBarShift(CS_PAIR[p],PERIOD_H1,decision-3600,true);
         for(int ri=1; ri<RANKINGS; ri++)
            ses[ri][p]=CsSessionAtrRatio(CS_PAIR[p],h1,settings.atrFast,SESSION_DAYS[ri]);
         m5[p]=x[p].move5;
         mt[p]=x[p].moveToday;
         x[p].costPips=TypicalCost(CS_PAIR[p]);
         Future(CS_PAIR[p],decision,r[p],x[p].costPips,o[p]);
        }
      if(ok<24)
        {
         skipped++;
         continue;
        }
      double s5[],st[];
      int b5[],bt[],u[];
      CsScores(m5,s5,b5,u);
      CsScores(mt,st,bt,u);
      int idx[];
      ArrayResize(idx,0);
      for(int p=0; p<CS_PAIRS; p++)
        {
         if(m5[p]==EMPTY_VALUE)
            continue;
         CsJudge(x[p],CsBias(p,s5,st,bt,MinBreadth),filter);
         if(o[p].has)
           {
            int n=ArraySize(idx);
            ArrayResize(idx,n+1);
            idx[n]=p;
           }
         string head=StringFormat("%d,%s,%.5f,%.5f,%.5f,%.8f,%.6f,%.6f,",(long)decision,CS_PAIR[p],r[p].price,r[p].c5,r[p].dayOpen,r[p].atrD1,r[p].atrH1,r[p].pip);
         string mid=StringFormat("%.8f,%.8f,%.8f,%.1f,%.2f,%.8f,%.8f,%d,%d,%.8f,",x[p].efficiency,x[p].atrRatio,x[p].adrUsed,x[p].brickPips,x[p].costPips,
                                 x[p].move5,x[p].moveToday,x[p].bias,x[p].pass ? 1 : 0,x[p].rank);
         string tail=o[p].has ? StringFormat("%.4f,%.8f,%.6f,%.8f,%.8f,%.8f",o[p].pips,o[p].efficiency,r[p].atrLong,o[p].measure[0],o[p].measure[1],o[p].measure[2]) :
                     StringFormat(",,%.6f,,,",r[p].atrLong);
         tail+=StringFormat(",%.8f,%.8f",ses[1][p],ses[2][p]);
         FileWriteString(rows,head+mid+tail+"\r\n");
        }
      int n=ArraySize(idx);
      if(n<ShortlistSize*2)
        {
         skipped++;
         continue;
        }
      bool full=true;
      for(int k=0; k<n && full; k++)
         for(int ri=1; ri<RANKINGS; ri++)
            if(ses[ri][idx[k]]==EMPTY_VALUE)
               full=false;
      if(!full)
        {
         noSession++;
         continue;
        }
      decisions++;
      if(first==0)
         first=decision;
      last=decision;

      // Activity: the top pairs by efficiency x ATR ratio against every pair, same decision.
      SortByRank(idx,n,x);
      for(int mi=0; mi<=MEASURES; mi++)
        {
         double top=0,all=0;
         for(int k=0; k<n; k++)
           {
            double value=(mi<MEASURES) ? o[idx[k]].measure[mi] : o[idx[k]].efficiency;
            all+=value;
            if(k<ShortlistSize)
               top+=value;
           }
         AddLift(lift[mi],top/ShortlistSize,all/n);
        }

      // The same activity lift under each ranking, by session, and each same-hours ranking against the panel's.
      double topBy[RANKINGS][MEASURES+1];
      int groups[2]= {0,0};
      groups[1]=Group(decision);
      for(int ri=0; ri<RANKINGS; ri++)
        {
         double key[CS_PAIRS];
         for(int p=0; p<CS_PAIRS; p++)
            key[p]=(ri==0) ? x[p].rank : ((x[p].efficiency==EMPTY_VALUE || ses[ri][p]==EMPTY_VALUE) ? 0 : x[p].efficiency*ses[ri][p]);
         int ord[];
         ArrayResize(ord,n);
         ArrayCopy(ord,idx,0,0,n);
         SortBy(ord,n,key);
         for(int mi=0; mi<=MEASURES; mi++)
           {
            double top=0,all=0;
            for(int k=0; k<n; k++)
              {
               double value=(mi<MEASURES) ? o[ord[k]].measure[mi] : o[ord[k]].efficiency;
               all+=value;
               if(k<ShortlistSize)
                  top+=value;
              }
            topBy[ri][mi]=top/ShortlistSize;
            for(int gi=0; gi<2; gi++)
              {
               AddLift(rl[ri][groups[gi]][mi],topBy[ri][mi],all/n);
               if(ri>0)
                  AddLift(vs[ri][groups[gi]][mi],topBy[ri][mi],topBy[0][mi]);
              }
           }
        }

      // Direction, four ways.
      for(int var=0; var<VARIANTS; var++)
        {
         double atr[],gross[],net[];
         ArrayResize(atr,0);
         ArrayResize(gross,0);
         ArrayResize(net,0);
         int taken=0;
         for(int k=0; k<n; k++)
           {
            int p=idx[k];
            int d=0;
            if(var==0)
               d=(s5[CsBase(p)]>s5[CsQuote(p)]) ? 1 : ((s5[CsBase(p)]<s5[CsQuote(p)]) ? -1 : 0);
            if(var==1)
               d=(st[CsBase(p)]>st[CsQuote(p)]) ? 1 : ((st[CsBase(p)]<st[CsQuote(p)]) ? -1 : 0);
            if(var==2)
               d=x[p].bias;
            if(var==3)
               d=(x[p].pass && taken<ShortlistSize) ? x[p].bias : 0;
            if(d==0)
               continue;
            taken++;
            int m=ArraySize(atr);
            ArrayResize(atr,m+1);
            ArrayResize(gross,m+1);
            ArrayResize(net,m+1);
            atr[m]=d*o[p].atrUnits;
            gross[m]=d*o[p].pips;
            net[m]=gross[m]-x[p].costPips;
           }
         AddDecision(v[var],atr,gross,net,ArraySize(atr));
        }
     }

   Line("");
   Line(StringFormat("Decisions %d from %s to %s (%d skipped for missing data, %d for too little history for the same-hours ATR)",
                     decisions,TimeToString(first),TimeToString(last),skipped,noSession));
   Line("");
   Line(StringFormat("Activity, next %d h: top %d by efficiency x ATR ratio against all pairs",HorizonHours,ShortlistSize));
   Line(StringFormat("  %-46s %8s %8s %6s %8s %7s","Measure","top","all","x","top won","t"));
   for(int mi=0; mi<=MEASURES && decisions>1; mi++)
     {
      string name=(mi<MEASURES) ? MEASURE_NAME[mi] : "efficiency (net move / path)";
      double top=lift[mi].top/lift[mi].decisions,all=lift[mi].all/lift[mi].decisions;
      Line(StringFormat("  %-46s %8.3f %8.3f %6.2f %7.1f%% %7.2f",name,top,all,(all!=0) ? top/all : 0,100.0*lift[mi].wins/lift[mi].decisions,LiftT(lift[mi])));
      FileWriteString(sum,StringFormat("%s,%d,%d,%d,%.8f,%.8f,%.8f,%.8f\r\n",name,lift[mi].decisions,lift[mi].wins,0,top,all,0.0,LiftT(lift[mi])));
     }
   Line("");
   Line(StringFormat("Rankings, next %d h: top %d against all pairs; 'vs panel t' compares the top with the panel ranking's top",HorizonHours,ShortlistSize));
   for(int mi=0; mi<=MEASURES && decisions>1; mi++)
     {
      string mname=(mi<MEASURES) ? MEASURE_NAME[mi] : "efficiency (net move / path)";
      Line("  "+mname);
      Line(StringFormat("    %-34s %-18s %9s %8s %8s %6s %7s %10s","Ranking","Decisions","n","top","all","x","t","vs panel t"));
      for(int ri=0; ri<RANKINGS; ri++)
         for(int gi=0; gi<GROUPS; gi++)
           {
            Lift l=rl[ri][gi][mi];
            if(l.decisions<2)
               continue;
            double top=l.top/l.decisions,all=l.all/l.decisions;
            string vt=(ri>0) ? StringFormat("%10.2f",LiftT(vs[ri][gi][mi])) : StringFormat("%10s","-");
            Line(StringFormat("    %-34s %-18s %9d %8.3f %8.3f %6.2f %7.2f %s",RANK_NAME[ri],GROUP_NAME[gi],l.decisions,top,all,(all!=0) ? top/all : 0,LiftT(l),vt));
            string key=RANK_NAME[ri]+" | "+GROUP_NAME[gi]+" | "+mname;
            FileWriteString(sum,StringFormat("%s,%d,%d,%d,%.8f,%.8f,%.8f,%.8f\r\n",key,l.decisions,l.wins,0,top,all,0.0,LiftT(l)));
            if(ri>0)
              {
               Lift w=vs[ri][gi][mi];
               FileWriteString(sum,StringFormat("vs panel | %s,%d,%d,%d,%.8f,%.8f,%.8f,%.8f\r\n",key,w.decisions,w.wins,0,
                                                w.top/w.decisions,w.all/w.decisions,0.0,LiftT(w)));
              }
           }
     }
   Line("");
   Line(StringFormat("Direction, next %d h (t over decisions)",HorizonHours));
   Line(StringFormat("  %-46s %9s %8s %7s %9s %9s %9s %7s","Rule","decisions","trades","hit %","ATRs/tr","gross/tr","net/tr","t"));
   for(int var=0; var<VARIANTS; var++)
     {
      int tr=MathMax(v[var].trades,1);
      double t=SeriesT(v[var]);
      Line(StringFormat("  %-46s %9d %8d %7.1f %9.3f %9.2f %9.2f %7.2f",names[var],v[var].decisions,v[var].trades,100.0*v[var].hits/tr,
                        v[var].sumAtr/tr,v[var].sumGross/tr,v[var].sumNet/tr,t));
      FileWriteString(sum,StringFormat("%s,%d,%d,%d,%.8f,%.8f,%.8f,%.8f\r\n",names[var],v[var].decisions,v[var].trades,v[var].hits,
                                       v[var].sumAtr/tr,v[var].sumGross/tr,v[var].sumNet/tr,t));
     }
   Line("");
   Line("END");
   FileClose(rows);
   FileClose(sum);
   FileClose(out);
   Print("CurrencyStudy: done.");
   if(CloseTerminalWhenDone)
      TerminalClose(0);
  }
//+------------------------------------------------------------------+
