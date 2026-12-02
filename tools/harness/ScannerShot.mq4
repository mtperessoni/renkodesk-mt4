//+------------------------------------------------------------------+
//|                                                  ScannerShot.mq4 |
//| Harness script for the MRScanner profile: waits for the panel,    |
//| saves a screenshot, asks it to open the top pair, waits for the   |
//| Mean Renko chart, saves screenshots of it and of the panel, writes|
//| MQL4\Files\ScannerShot.txt and closes the terminal.               |
//| Copy it to MQL4\Scripts of the portable terminal; not deployed.   |
//+------------------------------------------------------------------+
#property strict
#property script_show_inputs

input int WaitSeconds = 480; // Longest wait for each step
input int RenkoPeriod = 63;  // Offline period the scanner opens

int g_out=-1;
void Line(const string s) { if(g_out>=0) { FileWriteString(g_out,s+"\r\n"); FileFlush(g_out); } }

long FindScanner()
  {
   for(long id=ChartFirst(); id>=0; id=ChartNext(id))
      if(ObjectFind(id,"CurrencyScanner.state")>=0)
         return(id);
   return(-1);
  }

long FindOffline()
  {
   for(long id=ChartFirst(); id>=0; id=ChartNext(id))
      if(ChartPeriod(id)==RenkoPeriod)
         return(id);
   return(-1);
  }

string Get(const long chart,const string name)
  {
   return(ObjectFind(chart,name)>=0 ? ObjectGetString(chart,name,OBJPROP_TEXT) : "");
  }

void Shot(const long chart,const string file)
  {
   ChartRedraw(chart);
   Sleep(1500);
   bool ok=ChartScreenShot(chart,file,1280,720,ALIGN_LEFT);
   Line(StringFormat("screenshot %s: %s",file,ok ? "saved" : "failed, error "+IntegerToString(GetLastError())));
  }

void OnStart()
  {
   g_out=FileOpen("ScannerShot.txt",FILE_WRITE|FILE_TXT|FILE_ANSI);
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
      Finish();
      return;
     }
   Line(StringFormat("panel ready after %d s",(GetTickCount()-start)/1000));
   Sleep(3000);
   for(int k=0; k<8; k++)
     {
      string c="CurrencyScanner.c"+IntegerToString(k);
      Line(StringFormat("ccy %s 5d %s today %s breadth %s",Get(sc,c+".n"),Get(sc,c+".v5"),Get(sc,c+".vt"),Get(sc,c+".br")));
     }
   for(int k=0; k<8; k++)
     {
      string r="CurrencyScanner.r"+IntegerToString(k);
      if(Get(sc,r+".pair")=="")
         continue;
      Line(StringFormat("row %d %s %s eff %s atr %s range %s cost %s brick %s %s",k,Get(sc,r+".pair"),Get(sc,r+".side"),Get(sc,r+".eff"),
                        Get(sc,r+".atr"),Get(sc,r+".adr"),Get(sc,r+".cost"),Get(sc,r+".brick"),Get(sc,r+".why")));
     }
   Line("top "+Get(sc,"CurrencyScanner.top"));
   Shot(sc,"scanner.png");

   EventChartCustom(sc,7401,0,0,"");
   long off=-1;
   start=GetTickCount();
   while(!IsStopped() && off<0 && GetTickCount()-start<(uint)WaitSeconds*1000)
     {
      Sleep(1000);
      off=FindOffline();
     }
   if(off<0)
     {
      Line("renko chart never opened; panel status: "+Get(sc,"CurrencyScanner.status"));
      Shot(sc,"scanner-open.png");
      Finish();
      return;
     }
   Line(StringFormat("renko chart %s M%d opened after %d s",ChartSymbol(off),ChartPeriod(off),(GetTickCount()-start)/1000));
   Sleep(15000);
   Line(StringFormat("renko bars %d",iBars(ChartSymbol(off),(ENUM_TIMEFRAMES)RenkoPeriod)));
   Shot(off,"renko.png");
   Line("panel status: "+Get(sc,"CurrencyScanner.status"));
   Shot(sc,"scanner-open.png");
   Finish();
  }

// A screenshot taken just before the close can be lost, so the close waits a few seconds.
void Finish()
  {
   Line("END");
   FileClose(g_out);
   Sleep(5000);
   TerminalClose(0);
  }
//+------------------------------------------------------------------+
