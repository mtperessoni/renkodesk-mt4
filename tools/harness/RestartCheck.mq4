//+------------------------------------------------------------------+
//|                                                 RestartCheck.mq4 |
//| Harness script for the MRScanner profile, run twice around a     |
//| terminal restart. Phase 1 opens pairs through the scanner, moves |
//| and minimizes the panel, logs the charts and closes the terminal |
//| so it saves the profile. Phase 2 logs the same after the restart.|
//| Writes MQL4\Files\RestartCheck<phase>.txt.                        |
//| Copy it to MQL4\Scripts of the portable terminal; not deployed.   |
//+------------------------------------------------------------------+
#property strict
#property script_show_inputs

input int    Phase       = 1;               // 1 before the restart, 2 after it
input string Pairs       = "EURJPY,GBPCHF"; // Pairs opened through the scanner in phase 1
input int    WaitSeconds = 480;             // Longest wait for each step
input int    RenkoPeriod = 63;              // Offline period the scanner opens
input int    SettleSeconds = 30;            // Time the builders run before the charts are logged

int g_out=-1;
void Line(const string s) { if(g_out>=0) { FileWriteString(g_out,s+"\r\n"); FileFlush(g_out); } }

long FindScanner()
  {
   for(long id=ChartFirst(); id>=0; id=ChartNext(id))
      if(ObjectFind(id,"CurrencyScanner.state")>=0)
         return(id);
   return(-1);
  }

long FindOffline(const string sym)
  {
   for(long id=ChartFirst(); id>=0; id=ChartNext(id))
      if(ChartPeriod(id)==RenkoPeriod && ChartSymbol(id)==sym)
         return(id);
   return(-1);
  }

string Get(const long chart,const string name)
  {
   return(ObjectFind(chart,name)>=0 ? ObjectGetString(chart,name,OBJPROP_TEXT) : "");
  }

void Panel(const long sc)
  {
   Line(StringFormat("panel state %s, mode objects: strip %s, tab %s; at %d,%d from the %s",Get(sc,"CurrencyScannerState"),
                     (ObjectFind(sc,"CurrencyScanner.btn.max")>=0) ? "yes" : "no",(ObjectFind(sc,"CurrencyScanner.btn.tab")>=0) ? "yes" : "no",
                     ObjectGetInteger(sc,"CurrencyScanner.bg",OBJPROP_XDISTANCE),ObjectGetInteger(sc,"CurrencyScanner.bg",OBJPROP_YDISTANCE),
                     (ObjectGetInteger(sc,"CurrencyScanner.bg",OBJPROP_CORNER)==CORNER_RIGHT_UPPER) ? "right" : "left"));
  }

void Charts()
  {
   for(long id=ChartFirst(); id>=0; id=ChartNext(id))
     {
      string ind="";
      for(int w=0; w<(int)ChartGetInteger(id,CHART_WINDOWS_TOTAL); w++)
         for(int i=0; i<ChartIndicatorsTotal(id,w); i++)
            ind+=(ind=="" ? "" : " ")+ChartIndicatorName(id,w,i);
      string bars=(ChartPeriod(id)==RenkoPeriod) ? StringFormat(", %d bricks, last close %s",iBars(ChartSymbol(id),RenkoPeriod),
                  DoubleToString(iClose(ChartSymbol(id),RenkoPeriod,0),(int)MarketInfo(ChartSymbol(id),MODE_DIGITS))) : "";
      Line(StringFormat("chart %s M%d, indicators [%s]%s",ChartSymbol(id),ChartPeriod(id),ind,bars));
     }
  }

void OnStart()
  {
   g_out=FileOpen("RestartCheck"+IntegerToString(Phase)+".txt",FILE_WRITE|FILE_TXT|FILE_ANSI);
   long sc=-1;
   uint start=GetTickCount();
   while(!IsStopped() && GetTickCount()-start<(uint)WaitSeconds*1000)
     {
      sc=FindScanner();
      if(sc>=0 && Get(sc,"CurrencyScanner.state")=="ready")
         break;
      Sleep(1000);
     }
   if(sc<0 || Get(sc,"CurrencyScanner.state")!="ready")
     {
      Line("panel never became ready");
      Finish(Phase==1);
      return;
     }
   Line(StringFormat("phase %d: panel ready after %d s",Phase,(GetTickCount()-start)/1000));
   if(Phase==2)
     {
      // Read the state before anything else can change it, on every chart that runs the panel.
      for(long id=ChartFirst(); id>=0; id=ChartNext(id))
         if(ObjectFind(id,"CurrencyScanner.state")>=0)
            Panel(id);
      Sleep(SettleSeconds*1000);
      Charts();
      Finish(false);
      return;
     }

   string list[];
   int n=StringSplit(Pairs,',',list);
   for(int k=0; k<n; k++)
     {
      EventChartCustom(sc,7401,0,0,list[k]);
      long off=-1;
      start=GetTickCount();
      while(!IsStopped() && off<0 && GetTickCount()-start<(uint)WaitSeconds*1000)
        {
         Sleep(1000);
         off=FindOffline(list[k]);
        }
      Line(off>=0 ? StringFormat("opened %s M%d after %d s",list[k],RenkoPeriod,(GetTickCount()-start)/1000)
           : "never opened "+list[k]+"; panel status: "+Get(sc,"CurrencyScanner.status"));
     }
   Sleep(SettleSeconds*1000);
   // A state the panel never starts in: minimized, bottom right.
   ChartSetInteger(sc,CHART_BRING_TO_TOP,true);
   Sleep(2000);
   EventChartCustom(sc,7402,0,0,"min");
   Sleep(2500);
   while(!IsStopped() && StringFind(Get(sc,"CurrencyScannerState"),"1;2;")!=0 && GetTickCount()-start<(uint)WaitSeconds*1000)
     {
      EventChartCustom(sc,7402,0,0,"corner");
      Sleep(2500);
     }
   Panel(sc);
   Charts();
   Finish(true);
  }

// The terminal saves the profile only on a graceful close, so phase 1 closes it itself.
void Finish(const bool close)
  {
   Line("END");
   FileClose(g_out);
   Sleep(5000);
   if(close)
      TerminalClose(0);
  }
//+------------------------------------------------------------------+
