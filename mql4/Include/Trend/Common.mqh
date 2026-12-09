//+------------------------------------------------------------------+
//|                                                    Trend/Common.mqh |
//| Shared by TrendMA, TrendHisto and VwapVwma: price sources, the     |
//| VWAP anchors, the VWMA and the brick-size estimate.               |
//| All arrays are indexed oldest first (ArraySetAsSeries false).     |
//+------------------------------------------------------------------+

enum VwapAnchor
  {
   ANCHOR_DAILY,   // restarts every day at the reset hour
   ANCHOR_WEEKLY,  // restarts every Monday at the reset hour
   ANCHOR_MONTHLY, // restarts on the 1st of each month at the reset hour
   ANCHOR_ROLLING  // the last N bars
  };

// TrendMA's arrows. ARROW_NONE is 0 on purpose: charts saved with the old default (0, then the
// pullback arrows) open with arrows off.
enum TrendArrowKind
  {
   ARROW_NONE,     // no arrows
   ARROW_PULLBACK, // the brick that resumes the trend after a pullback
   ARROW_SCORE     // the bar where the score reaches SignalScore
  };

//+------------------------------------------------------------------+
double TcPrice(const ENUM_APPLIED_PRICE p,const double o,const double h,const double l,const double c)
  {
   switch(p)
     {
      case PRICE_OPEN:
         return(o);
      case PRICE_HIGH:
         return(h);
      case PRICE_LOW:
         return(l);
      case PRICE_MEDIAN:
         return((h+l)/2.0);
      case PRICE_TYPICAL:
         return((h+l+c)/3.0);
      case PRICE_WEIGHTED:
         return((h+l+2.0*c)/4.0);
     }
   return(c);
  }

//+------------------------------------------------------------------+
int TcSign(const double a,const double b)
  {
   return((a>b) ? 1 : ((a<b) ? -1 : 0));
  }

//+------------------------------------------------------------------+
// A value that changes when a new VWAP period starts. Bar times of a renko chart are the brick
// open times, so the anchors follow the clock, not the brick count. Weeks start on Monday.
long TcPeriodKey(const datetime t,const VwapAnchor anchor,const int resetHour)
  {
   datetime s=t-resetHour*3600;
   if(anchor==ANCHOR_MONTHLY)
      return((long)TimeYear(s)*12+TimeMonth(s));
   long day=(long)(s/86400);
   if(anchor==ANCHOR_WEEKLY)
      return((day+3)/7);
   return(day);
  }

//+------------------------------------------------------------------+
// Volume weighted moving average of the last len bars, ending at bar i.
double TcVwma(const int i,const int len,const ENUM_APPLIED_PRICE src,
              const double &o[],const double &h[],const double &l[],const double &c[],const long &v[])
  {
   if(len<2 || i<len-1)
      return(EMPTY_VALUE);
   double sv=0,spv=0;
   for(int k=i-len+1; k<=i; k++)
     {
      double w=(double)v[k];
      sv+=w;
      spv+=TcPrice(src,o[k],h[k],l[k],c[k])*w;
     }
   return((sv>0) ? spv/sv : EMPTY_VALUE);
  }

//+------------------------------------------------------------------+
// Rolling VWAP of the last bars bars ending at bar i, with the volume weighted standard deviation.
bool TcVwapWindow(const int i,const int bars,const ENUM_APPLIED_PRICE src,
                  const double &o[],const double &h[],const double &l[],const double &c[],const long &v[],
                  double &vwap,double &sd)
  {
   if(bars<2 || i<bars-1)
      return(false);
   double sv=0,spv=0,spp=0;
   for(int k=i-bars+1; k<=i; k++)
     {
      double w=(double)v[k];
      double p=TcPrice(src,o[k],h[k],l[k],c[k]);
      sv+=w;
      spv+=p*w;
      spp+=p*p*w;
     }
   if(sv<=0)
      return(false);
   vwap=spv/sv;
   sd=MathSqrt(MathMax(spp/sv-vwap*vwap,0.0));
   return(true);
  }

//+------------------------------------------------------------------+
// Anchored VWAP: the three arrays hold the running sums of the current period, so a recalculation
// of the last bars finds the previous bar's sums. restart is true on the first bar of a period.
bool TcVwapSession(const int i,const bool restart,const double price,const double vol,
                   double &sv[],double &spv[],double &spp[],double &vwap,double &sd)
  {
   bool fresh=(restart || i==0);
   sv[i]=(fresh ? 0 : sv[i-1])+vol;
   spv[i]=(fresh ? 0 : spv[i-1])+price*vol;
   spp[i]=(fresh ? 0 : spp[i-1])+price*price*vol;
   if(sv[i]<=0)
      return(false);
   vwap=spv[i]/sv[i];
   sd=MathSqrt(MathMax(spp[i]/sv[i]-vwap*vwap,0.0));
   return(true);
  }

//+------------------------------------------------------------------+
// Brick size estimate: the mean body of the last bars bars ending at bar i. A Mean Renko brick is
// always one body, so this is the brick size; on a time chart it is a volatility unit.
double TcBodyUnit(const int i,const int bars,const double &o[],const double &c[])
  {
   int from=MathMax(0,i-bars+1);
   double s=0;
   for(int k=from; k<=i; k++)
      s+=MathAbs(c[k]-o[k]);
   double unit=s/(i-from+1);
   return((unit>0) ? unit : Point);
  }
//+------------------------------------------------------------------+
