//+------------------------------------------------------------------+
//|                                                     Strength.mqh |
//| Currency strength from the 28 pairs of the eight majors, and the  |
//| pair filter built on it. Pure arithmetic: the callers read prices.|
//+------------------------------------------------------------------+
#property strict

#define CS_CURRENCIES 8
#define CS_PAIRS      28
#define CS_PEERS      7

string CS_CCY[CS_CURRENCIES]= {"USD","EUR","GBP","JPY","CHF","AUD","NZD","CAD"};
string CS_PAIR[CS_PAIRS]=
  {
   "EURUSD","GBPUSD","AUDUSD","NZDUSD","USDJPY","USDCHF","USDCAD",
   "EURGBP","EURJPY","EURCHF","EURAUD","EURNZD","EURCAD",
   "GBPJPY","GBPCHF","GBPAUD","GBPNZD","GBPCAD",
   "AUDJPY","AUDCHF","AUDNZD","AUDCAD",
   "NZDJPY","NZDCHF","NZDCAD",
   "CADJPY","CADCHF","CHFJPY"
  };

int CsCurrency(const string code)
  {
   for(int c=0; c<CS_CURRENCIES; c++)
      if(CS_CCY[c]==code)
         return(c);
   return(-1);
  }

int CsBase(const int p)  { return(CsCurrency(StringSubstr(CS_PAIR[p],0,3))); }
int CsQuote(const int p) { return(CsCurrency(StringSubstr(CS_PAIR[p],3,3))); }

// Each pair's move, in ATRs, counts for its base currency and against its quote currency.
// A currency's score is the mean over its pairs with data; breadth counts the pairs it gained in.
// Pairs without data carry EMPTY_VALUE and are left out.
void CsScores(const double &move[],double &score[],int &breadth[],int &used[])
  {
   ArrayResize(score,CS_CURRENCIES);
   ArrayResize(breadth,CS_CURRENCIES);
   ArrayResize(used,CS_CURRENCIES);
   ArrayInitialize(score,0);
   ArrayInitialize(breadth,0);
   ArrayInitialize(used,0);
   for(int p=0; p<CS_PAIRS; p++)
     {
      if(move[p]==EMPTY_VALUE)
         continue;
      int b=CsBase(p),q=CsQuote(p);
      score[b]+=move[p];
      score[q]-=move[p];
      used[b]++;
      used[q]++;
      if(move[p]>0)
         breadth[b]++;
      if(move[p]<0)
         breadth[q]++;
     }
   for(int c=0; c<CS_CURRENCIES; c++)
      score[c]=(used[c]>0) ? score[c]/used[c] : EMPTY_VALUE;
  }

// Net move over the path travelled, 0 to 1, over the n steps ending at `last` (oldest first).
double CsEfficiency(const double &close[],const int last,const int n)
  {
   if(n<1 || last-n<0)
      return(EMPTY_VALUE);
   double path=0;
   for(int k=last-n+1; k<=last; k++)
      path+=MathAbs(close[k]-close[k-1]);
   return((path>0) ? MathAbs(close[last]-close[last-n])/path : 0);
  }

// Mean true range of the `fast` newest bars over the mean true range of the same clock hours on
// the `days` earlier days that have at least half of those bars. Bars come newest first; days
// with no bars (weekends, holidays) are skipped. EMPTY_VALUE when the history is too short.
double CsSessionRatio(const datetime &time[],const double &tr[],const int count,const int fast,const int days)
  {
   if(fast<1 || days<1 || count<fast)
      return(EMPTY_VALUE);
   double now=0;
   for(int k=0; k<fast; k++)
      now+=tr[k];
   now/=fast;
   datetime start=time[fast-1],end=time[0]+3600;
   double total=0;
   int bars=0,found=0,j=fast;
   for(int d=1; found<days && j<count; d++)
     {
      datetime lo=start-(datetime)d*86400,hi=end-(datetime)d*86400;
      while(j<count && time[j]>=hi)
         j++;
      double s=0;
      int n=0;
      while(j<count && time[j]>=lo)
        {
         s+=tr[j];
         n++;
         j++;
        }
      if(n*2>=fast)
        {
         total+=s;
         bars+=n;
         found++;
        }
     }
   if(found<days || bars==0 || total<=0)
      return(EMPTY_VALUE);
   return(now/(total/bars));
  }

struct CsFilter
  {
   int               minBreadth;   // the strong side gained in at least this many of its 7 pairs today
   double            maxAdrUsed;   // share of the average daily range already used today
   double            maxCostBrick; // cost as a share of the suggested brick
  };

struct CsPair
  {
   double            move5;      // move since the close five days back, in daily ATRs
   double            moveToday;  // move since today's open, in daily ATRs
   double            efficiency; // H1 efficiency ratio
   double            atrRatio;   // recent H1 ATR over its long average
   double            adrUsed;    // today's range over the average daily range
   double            costPips;   // spread plus commission
   double            brickPips;  // suggested brick
   int               bias;       // +1 buy, -1 sell, 0 none
   bool              pass;       // bias and every filter
   double            rank;       // activity: efficiency times ATR ratio
   string            why;        // first filter that failed
  };

// Bias: the base currency stronger than the quote over five days and today, with today's breadth
// on the strong side at least minBreadth and on the weak side at most 7 - minBreadth.
int CsBias(const int p,const double &score5[],const double &scoreToday[],const int &breadthToday[],const int minBreadth)
  {
   int b=CsBase(p),q=CsQuote(p);
   if(score5[b]==EMPTY_VALUE || score5[q]==EMPTY_VALUE || scoreToday[b]==EMPTY_VALUE || scoreToday[q]==EMPTY_VALUE)
      return(0);
   double gap5=score5[b]-score5[q],gapToday=scoreToday[b]-scoreToday[q];
   if(gap5>0 && gapToday>0 && breadthToday[b]>=minBreadth && breadthToday[q]<=CS_PEERS-minBreadth)
      return(1);
   if(gap5<0 && gapToday<0 && breadthToday[q]>=minBreadth && breadthToday[b]<=CS_PEERS-minBreadth)
      return(-1);
   return(0);
  }

void CsJudge(CsPair &x,const int bias,const CsFilter &f)
  {
   x.bias=bias;
   x.rank=(x.efficiency==EMPTY_VALUE || x.atrRatio==EMPTY_VALUE) ? 0 : x.efficiency*x.atrRatio;
   x.why="";
   if(bias==0)
      x.why="no bias";
   else
      if(x.adrUsed==EMPTY_VALUE || x.adrUsed>f.maxAdrUsed)
         x.why="range used";
      else
         if(x.brickPips<=0 || x.costPips/x.brickPips>f.maxCostBrick)
            x.why="cost";
   x.pass=(x.why=="");
  }

// Suggested brick: a share of the H1 ATR, rounded to 0.2 pip, at least one pip. On a 5-digit quote
// 0.2 pip is 2 points, so the brick's middle stays on the price grid the builder requires.
double CsBrick(const double atrPips,const double factor)
  {
   double b=MathRound(atrPips*factor*5)/5;
   return(MathMax(1.0,b));
  }
//+------------------------------------------------------------------+
