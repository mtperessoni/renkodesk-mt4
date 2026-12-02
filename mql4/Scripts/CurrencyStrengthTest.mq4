//+------------------------------------------------------------------+
//|                                         CurrencyStrengthTest.mq4 |
//| Hand-computed cases for Strength.mqh. Writes                     |
//| MQL4\Files\CurrencyStrengthTest.txt.                             |
//+------------------------------------------------------------------+
#property strict
#include <CurrencyStrength\Strength.mqh>

int g_out=-1,g_pass=0,g_fail=0;

void Log(const string s) { if(g_out>=0) FileWriteString(g_out,s+"\r\n"); }

void Near(const string name,const double got,const double want)
  {
   if(MathAbs(got-want)<1e-9)
      g_pass++;
   else
     {
      g_fail++;
      Log(StringFormat("FAIL %s: got %.10f, want %.10f",name,got,want));
     }
  }

void Moves(double &m[],const double value)
  {
   ArrayResize(m,CS_PAIRS);
   ArrayInitialize(m,value);
  }

int Pair(const string name)
  {
   for(int p=0; p<CS_PAIRS; p++)
      if(CS_PAIR[p]==name)
         return(p);
   return(-1);
  }

void OnStart()
  {
   g_out=FileOpen("CurrencyStrengthTest.txt",FILE_WRITE|FILE_TXT|FILE_ANSI);

   // Every currency appears in exactly seven pairs, once against each other currency.
   int seen[CS_CURRENCIES][CS_CURRENCIES];
   ArrayInitialize(seen,0);
   int count[CS_CURRENCIES];
   ArrayInitialize(count,0);
   for(int p=0; p<CS_PAIRS; p++)
     {
      int b=CsBase(p),q=CsQuote(p);
      Near("pair.known."+CS_PAIR[p],(b>=0 && q>=0 && b!=q) ? 1 : 0,1);
      count[b]++;
      count[q]++;
      seen[b][q]++;
      seen[q][b]++;
     }
   for(int c=0; c<CS_CURRENCIES; c++)
     {
      Near("peers."+CS_CCY[c],count[c],7);
      for(int d=0; d<CS_CURRENCIES; d++)
         if(d!=c)
            Near("once."+CS_CCY[c]+CS_CCY[d],seen[c][d],1);
     }

   // One pair moves: its base gains 1/7, its quote loses 1/7, nobody else moves.
   double m[],score[];
   int breadth[],used[];
   Moves(m,0);
   m[Pair("EURUSD")]=1.4;
   CsScores(m,score,breadth,used);
   Near("one.EUR",score[CsCurrency("EUR")],0.2);
   Near("one.USD",score[CsCurrency("USD")],-0.2);
   Near("one.JPY",score[CsCurrency("JPY")],0);
   Near("one.breadthEUR",breadth[CsCurrency("EUR")],1);
   Near("one.breadthUSD",breadth[CsCurrency("USD")],0);

   // A currency quoted second gains when the pair falls: USDJPY -0.7 is +0.1 for JPY.
   Moves(m,0);
   m[Pair("USDJPY")]=-0.7;
   CsScores(m,score,breadth,used);
   Near("quote.JPY",score[CsCurrency("JPY")],0.1);
   Near("quote.breadthJPY",breadth[CsCurrency("JPY")],1);

   // Missing pairs are left out of the mean: USD over the six pairs left.
   Moves(m,0);
   m[Pair("EURUSD")]=EMPTY_VALUE;
   m[Pair("USDJPY")]=0.6;
   CsScores(m,score,breadth,used);
   Near("missing.usedUSD",used[CsCurrency("USD")],6);
   Near("missing.USD",score[CsCurrency("USD")],0.1);
   Near("missing.EUR",score[CsCurrency("EUR")],0);

   // USD strong against all: every USD pair moves 1 ATR in USD's favour.
   Moves(m,0);
   for(int p=0; p<CS_PAIRS; p++)
     {
      if(CsBase(p)==CsCurrency("USD"))
         m[p]=1;
      if(CsQuote(p)==CsCurrency("USD"))
         m[p]=-1;
     }
   CsScores(m,score,breadth,used);
   Near("usd.score",score[CsCurrency("USD")],1);
   Near("usd.breadth",breadth[CsCurrency("USD")],7);
   Near("usd.EUR",score[CsCurrency("EUR")],-1.0/7);
   double s5[],st[];
   int b5[],bt[],u[];
   CsScores(m,s5,b5,u);
   CsScores(m,st,bt,u);
   Near("bias.USDJPY",CsBias(Pair("USDJPY"),s5,st,bt,5),1);
   Near("bias.EURUSD",CsBias(Pair("EURUSD"),s5,st,bt,5),-1);
   Near("bias.EURJPY",CsBias(Pair("EURJPY"),s5,st,bt,5),0);
   // Today against the five days: no bias.
   double flipped[];
   Moves(flipped,0);
   for(int p=0; p<CS_PAIRS; p++)
      flipped[p]=(m[p]==EMPTY_VALUE) ? EMPTY_VALUE : -m[p];
   CsScores(flipped,st,bt,u);
   Near("bias.disagree",CsBias(Pair("USDJPY"),s5,st,bt,5),0);

   // Efficiency: a straight line is 1, there and back is 0, 3 up and 1 down over 4 steps is 0.5.
   double line[]= {1,2,3,4,5};
   double back[]= {1,2,3,2,1};
   double mixed[]= {1,2,3,4,3};
   Near("eff.line",CsEfficiency(line,4,4),1);
   Near("eff.back",CsEfficiency(back,4,4),0);
   Near("eff.mixed",CsEfficiency(mixed,4,4),0.5);
   Near("eff.short",CsEfficiency(line,2,3),EMPTY_VALUE);

   // Filters, in order: bias, range used, cost.
   CsFilter f;
   f.minBreadth=5;
   f.maxAdrUsed=0.7;
   f.maxCostBrick=0.35;
   CsPair x;
   ZeroMemory(x);
   x.efficiency=0.5;
   x.atrRatio=1.2;
   x.adrUsed=0.5;
   x.costPips=0.6;
   x.brickPips=2;
   CsJudge(x,1,f);
   Near("judge.pass",x.pass ? 1 : 0,1);
   Near("judge.rank",x.rank,0.6);
   CsJudge(x,0,f);
   Near("judge.noBias",(x.why=="no bias") ? 1 : 0,1);
   x.adrUsed=0.8;
   CsJudge(x,-1,f);
   Near("judge.range",(x.why=="range used") ? 1 : 0,1);
   x.adrUsed=0.5;
   x.costPips=0.8;
   CsJudge(x,-1,f);
   Near("judge.cost",(x.why=="cost") ? 1 : 0,1);

   // Brick: a share of the ATR rounded to 0.2 pip, never under one pip.
   Near("brick.round",CsBrick(8.6,0.25),2.2);
   Near("brick.down",CsBrick(8.3,0.25),2.0);
   Near("brick.step",CsBrick(11.0,0.25),2.8);
   Near("brick.min",CsBrick(2.0,0.25),1.0);
   for(int k=0; k<200; k++)
     {
      double b=CsBrick(4.0+k*0.137,0.25);
      Near("brick.evenPoints."+IntegerToString(k),MathMod(MathRound(b*10),2),0);
     }

   Session();

   Log(StringFormat("RESULT: %d passed, %d failed",g_pass,g_fail));
   FileClose(g_out);
  }

// Hourly bars, newest first, every true range 100 so a bar from the wrong hours shows at once.
void Hours(datetime &t[],double &tr[],const int n,const datetime newest)
  {
   ArrayResize(t,n);
   ArrayResize(tr,n);
   for(int k=0; k<n; k++)
     {
      t[k]=newest-k*3600;
      tr[k]=100;
     }
  }

void Drop(datetime &t[],double &tr[],const int k)
  {
   int n=ArraySize(t);
   for(int i=k; i<n-1; i++)
     {
      t[i]=t[i+1];
      tr[i]=tr[i+1];
     }
   ArrayResize(t,n-1);
   ArrayResize(tr,n-1);
  }

// The recent hours against the same clock hours on earlier days with data.
void Session()
  {
   datetime t[];
   double tr[];
   datetime wed=D'2026.12.02 10:00';

   // Window 09:00-10:00 averages 3; the two days before average 1.5.
   Hours(t,tr,80,wed);
   tr[0]=2;
   tr[1]=4;
   tr[24]=1;
   tr[25]=1;
   tr[48]=2;
   tr[49]=2;
   Near("session.basic",CsSessionRatio(t,tr,ArraySize(t),2,2),2.0);

   // A day with no bars (weekend, holiday) is skipped: the next earlier day counts instead.
   tr[72]=4;
   tr[73]=4;
   Drop(t,tr,25);
   Drop(t,tr,24);
   Near("session.skipsEmptyDay",CsSessionRatio(t,tr,ArraySize(t),2,2),1.0);

   // A day with half its hours still counts, over the bars it has.
   Hours(t,tr,80,wed);
   tr[0]=2;
   tr[1]=4;
   tr[24]=1;
   tr[48]=2;
   tr[49]=2;
   Drop(t,tr,25);
   Near("session.halfDay",CsSessionRatio(t,tr,ArraySize(t),2,2),1.8);

   // Over midnight: 23:00 and 00:00 match the same hours a day earlier.
   Hours(t,tr,60,D'2026.12.02 00:00');
   tr[0]=6;
   tr[1]=2;
   tr[24]=2;
   tr[25]=2;
   Near("session.midnight",CsSessionRatio(t,tr,ArraySize(t),2,1),2.0);

   // Too little history for the days asked: no value.
   Hours(t,tr,50,wed);
   Near("session.short",CsSessionRatio(t,tr,ArraySize(t),2,5),EMPTY_VALUE);
   Near("session.tooFew",CsSessionRatio(t,tr,1,2,1),EMPTY_VALUE);
  }
//+------------------------------------------------------------------+
