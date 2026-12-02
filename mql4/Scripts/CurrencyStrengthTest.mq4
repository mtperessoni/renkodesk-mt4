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

   Log(StringFormat("RESULT: %d passed, %d failed",g_pass,g_fail));
   FileClose(g_out);
  }
//+------------------------------------------------------------------+
