//+------------------------------------------------------------------+
//|                                           Slave_Receiver.mq5     |
//|                    Receptor v6.00 - Sincronización de SL y TP    |
//+------------------------------------------------------------------+
#property copyright "Experto Copy Trading"
#property version   "6.00"
#property strict

input string   InpChannel     = "Canal_Principal"; 
input double   InpRiskPercent = 1.0;               
input double   InpDefaultSL   = 500.0;             
input int      InpMagic       = 8888;              

string FileName;
string UltimaAccion = "Esperando señales...";
ulong  TicketBloqueado = 0; 
string MemoriaTickets = ""; 

int OnInit()
{
   FileName = InpChannel + "_State.csv";
   EventSetMillisecondTimer(500); 
   return(INIT_SUCCEEDED);
}

void OnDeinit(const int reason) { EventKillTimer(); Comment(""); }

void OnTimer()
{
   LeerYCopiar();
   ActualizarPantalla();
}

void LeerYCopiar()
{
   int handle = FileOpen(FileName, FILE_READ|FILE_CSV|FILE_COMMON, ',');
   if(handle == INVALID_HANDLE) return; 

   while(!FileIsEnding(handle))
   {
      ulong  m_ticket = (ulong)FileReadNumber(handle);
      string sym      = FileReadString(handle);
      if(sym == "") break; 
      
      long   type     = (long)FileReadNumber(handle); 
      double vol      = FileReadNumber(handle);
      double openPx   = FileReadNumber(handle); 
      double sl       = FileReadNumber(handle);
      double tp       = FileReadNumber(handle);

      string comentarioClave = "M_" + IntegerToString(m_ticket);

      // 1. Buscamos si ya tenemos esa operación abierta
      ulong ticket_esclava = ObtenerTicketEsclava(comentarioClave);

      // 2. LÓGICA DE APERTURA (Si NO existe y no está bloqueada)
      if(ticket_esclava == 0 && StringFind(MemoriaTickets, comentarioClave) < 0 && m_ticket != TicketBloqueado)
      {
         if(EjecutarCopia(sym, (ENUM_ORDER_TYPE)type, openPx, sl, tp, comentarioClave)) {
             MemoriaTickets += comentarioClave + "|";
         } else {
             TicketBloqueado = m_ticket; 
         }
      }
      // 3. 🛠️ LÓGICA DE MODIFICACIÓN (Si SÍ existe, revisamos si movieron el SL/TP)
      else if(ticket_esclava > 0)
      {
         ModificarPosicion(sym, ticket_esclava, (ENUM_ORDER_TYPE)type, openPx, sl, tp);
      }
   }
   FileClose(handle);
}

// 🛠️ FUNCIÓN MEJORADA: Ahora nos devuelve el número de ticket de la Esclava
ulong ObtenerTicketEsclava(string clave)
{
   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      ulong ticket = PositionGetTicket(i);
      string commentBroker = PositionGetString(POSITION_COMMENT);
      if(StringFind(commentBroker, clave) >= 0) return ticket; 
   }
   return 0;
}

// 🛠️ NUEVA FUNCIÓN: Sincronización en tiempo real de líneas SL y TP
void ModificarPosicion(string sym, ulong s_ticket, ENUM_ORDER_TYPE tipo, double m_open, double m_sl, double m_tp)
{
   // Leemos cómo está la orden actualmente en la Esclava
   double s_open = PositionGetDouble(POSITION_PRICE_OPEN);
   double s_sl   = PositionGetDouble(POSITION_SL);
   double s_tp   = PositionGetDouble(POSITION_TP);
   
   int digits = (int)SymbolInfoInteger(sym, SYMBOL_DIGITS);
   double point = SymbolInfoDouble(sym, SYMBOL_POINT);
   
   double target_sl = 0;
   double target_tp = 0;

   // Calculamos el nuevo precio objetivo basándonos en la distancia de la maestra
   if(m_sl > 0 && m_open > 0) {
      double dist_sl = MathAbs(m_open - m_sl);
      target_sl = (tipo == ORDER_TYPE_BUY) ? (s_open - dist_sl) : (s_open + dist_sl);
   }
   
   if(m_tp > 0 && m_open > 0) {
      double dist_tp = MathAbs(m_open - m_tp);
      target_tp = (tipo == ORDER_TYPE_BUY) ? (s_open + dist_tp) : (s_open - dist_tp);
   }

   // Redondeamos para evitar errores de decimales del broker
   target_sl = NormalizeDouble(target_sl, digits);
   target_tp = NormalizeDouble(target_tp, digits);
   s_sl = NormalizeDouble(s_sl, digits);
   s_tp = NormalizeDouble(s_tp, digits);

   // ¿Hubo un cambio real mayor a 1 punto?
   bool sl_cambio = (target_sl > 0 && MathAbs(target_sl - s_sl) > point);
   bool tp_cambio = (target_tp > 0 && MathAbs(target_tp - s_tp) > point);

   // Si la maestra quitó el SL/TP (lo puso en 0), nosotros también lo quitamos
   if(m_sl == 0 && s_sl != 0) { target_sl = 0; sl_cambio = true; }
   if(m_tp == 0 && s_tp != 0) { target_tp = 0; tp_cambio = true; }

   // Si detectamos un cambio, mandamos la actualización al broker
   if(sl_cambio || tp_cambio)
   {
      MqlTradeRequest req = {};
      MqlTradeResult  res = {};
      
      req.action   = TRADE_ACTION_SLTP;
      req.position = s_ticket;
      req.symbol   = sym;
      req.sl       = target_sl;
      req.tp       = target_tp;
      req.magic    = InpMagic;

      if(OrderSend(req, res)) {
         UltimaAccion = "🔄 LÍNEAS MOVIDAS Sincronizando: " + sym;
      }
   }
}

// Función de apertura de la versión anterior (Queda igual)
bool EjecutarCopia(string sym, ENUM_ORDER_TYPE tipo, double openPx_maestra, double sl_maestra, double tp_maestra, string comentario)
{
   double ask = SymbolInfoDouble(sym, SYMBOL_ASK);
   double bid = SymbolInfoDouble(sym, SYMBOL_BID);
   double spread_precio = ask - bid; 
   double current_price = (tipo == ORDER_TYPE_BUY) ? ask : bid;
   double point = SymbolInfoDouble(sym, SYMBOL_POINT);
   int digits = (int)SymbolInfoInteger(sym, SYMBOL_DIGITS);
   
   double distancia_sl = 0;
   double sl_final = 0;

   if(sl_maestra > 0 && openPx_maestra > 0) {
      distancia_sl = MathAbs(openPx_maestra - sl_maestra);
   } else {
      distancia_sl = InpDefaultSL * point;
   }

   if(distancia_sl <= spread_precio) {
      distancia_sl = spread_precio + (50 * point); 
   }

   sl_final = (tipo == ORDER_TYPE_BUY) ? (current_price - distancia_sl) : (current_price + distancia_sl);

   double tp_final = 0;
   if(tp_maestra > 0 && openPx_maestra > 0) {
      double distancia_tp = MathAbs(openPx_maestra - tp_maestra);
      tp_final = (tipo == ORDER_TYPE_BUY) ? (current_price + distancia_tp) : (current_price - distancia_tp);
   }

   double sl_distancia_puntos = distancia_sl / point; 
   double balance    = AccountInfoDouble(ACCOUNT_BALANCE);
   double riesgo_usd = balance * (InpRiskPercent / 100.0);
   
   double tick_size  = SymbolInfoDouble(sym, SYMBOL_TRADE_TICK_SIZE);
   double tick_value = SymbolInfoDouble(sym, SYMBOL_TRADE_TICK_VALUE);
   
   if(tick_size == 0 || tick_value == 0 || sl_distancia_puntos == 0) return false; 
   
   double valor_por_punto = (tick_value / tick_size) * point;
   double lote_calculado = riesgo_usd / (sl_distancia_puntos * valor_por_punto);

   double stepLot = SymbolInfoDouble(sym, SYMBOL_VOLUME_STEP);
   double minLot  = SymbolInfoDouble(sym, SYMBOL_VOLUME_MIN);
   double maxLot  = SymbolInfoDouble(sym, SYMBOL_VOLUME_MAX);
   
   lote_calculado = MathFloor(lote_calculado / stepLot) * stepLot;
   if(lote_calculado < minLot) lote_calculado = minLot;
   if(lote_calculado > maxLot) lote_calculado = maxLot;

   MqlTradeRequest req = {};
   MqlTradeResult  res = {};
   
   req.action       = TRADE_ACTION_DEAL;
   req.symbol       = sym;
   req.volume       = NormalizeDouble(lote_calculado, 2);
   req.type         = tipo;
   req.price        = NormalizeDouble(current_price, digits);
   
   if(sl_final > 0) req.sl = NormalizeDouble(sl_final, digits);
   if(tp_final > 0) req.tp = NormalizeDouble(tp_final, digits);
   
   req.deviation    = 50; 
   req.magic        = InpMagic;
   req.comment      = comentario; 
   req.type_filling = ORDER_FILLING_IOC;

   if(OrderSend(req, res)) {
      UltimaAccion = "✅ COPIADA: " + sym;
      return true; 
   }
   return false; 
}

void ActualizarPantalla()
{
   string texto = "\n\n   🤖 RECEPTOR ESCLAVO ACTIVADO\n";
   texto += "   Canal: " + InpChannel + "\n";
   texto += "   Riesgo: " + DoubleToString(InpRiskPercent, 1) + " %\n";
   texto += "   " + UltimaAccion;
   Comment(texto);
}