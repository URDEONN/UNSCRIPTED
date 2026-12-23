extends RefCounted
## Un minuto virtual por segundo simulado. La hora UTC de guardado es independiente.
const SEGUNDOS_DIA := 1440.
const VELOCIDADES := [1,2,3,5]
const MAX_PASOS := 6
var segundos := SEGUNDOS_DIA*.5
var factor := 1
var limitada := false

func intervalo(real: float,paso: float) -> float:
	var objetivo := real*factor
	var presupuesto := MAX_PASOS*paso
	limitada = objetivo>presupuesto
	return minf(objetivo,presupuesto)

# Elegir una fase de luz conserva el día y el tiempo físico de la ciudad.
func fijar_hora(h: int) -> void:
	if h>=0 and h<24:
		segundos = floorf(segundos/SEGUNDOS_DIA)*SEGUNDOS_DIA+h*(SEGUNDOS_DIA/24.)

func hora() -> float:
	return fposmod(segundos,SEGUNDOS_DIA)*24./SEGUNDOS_DIA

func texto() -> String:
	var minutos := floori(hora()*60.)
	return "Día %d   %02d:%02d"%[1+floori(segundos/SEGUNDOS_DIA),minutos/60,minutos%60]

func altura_solar() -> float:
	return -cos(TAU*hora()/24.)
