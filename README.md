# Copy-de-MT5

## Copy Trading Local para MetaTrader 5

Robot de copy trading local (misma PC) entre múltiples cuentas de MT5.

### Estado
**Beta 0.0** — Funcional en fase de desarrollo

### Características actuales
- Panel visual profesional con dos secciones: Copy Trading + Calculadora de Riesgo
- Rol configurable por instancia: Maestra o Esclava
- Comunicación via archivos CSV en carpeta común de MT5
- Cálculo automático de lote según % de riesgo por cuenta
- Clasificación de riesgo: Bajo / Medio / Alto con límites configurables
- Botones BUY / SELL con ejecución directa
- Cierres parciales: 25% / 50% / 75%
- Copy ON/OFF por instancia
- Detección automática de modo de filling del broker

### Archivos
- `CopyLocal_Pro.mq5` — EA principal (panel unificado, maestra + esclava)
- `Master_Transmitter.mq5` — Módulo transmisor independiente
- `Slave_Receiver.mq5` — Módulo receptor independiente

### Uso
1. Compilar en MetaEditor
2. Instancia 1: configurar como MAESTRA
3. Instancia 2+: configurar como ESCLAVA
4. Activar COPY ON en las cuentas deseadas
