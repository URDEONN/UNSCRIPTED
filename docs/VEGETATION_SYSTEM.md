# Vegetación de la comarca

world/vegetation/vivero.gd genera tres mallas por familia. Índices de 0 a 4 para copa ancha, alta de tronco fino, joven, envejecida y arbusto. La familia controla altura, radio, grosor, corteza y número de ramas. El tronco se estrecha en cuatro tramos. Cada horquilla sostiene ramilletes inclinados con transparencias recortadas, o ramas desnudas en ejemplares viejos. Una textura generada de 64² concentra hojas en racimos. El shader la consulta en 22 pasos por eje para que los reflejos mantengan tamaño aparente. No hay sprites de referencia.

Antes de alterar la distribución, comparar estas dos vistas. Usar nombres nuevos porque la captura individual evita sobrescribir PNG.

```powershell
.\tools\Ensayo.ps1 familiasA -Vivero -Zoom 36 -Pos '0,3,-6'
.\tools\Ensayo.ps1 familiasB -Vivero -Zoom 14 -Pos '9,4,-6' -Angulo 45
```

En el vivero se colocan cuatro muestras a coordenadas fijas para inspección y se omite la regla de exclusión normal. En el bosque, cada región usa dos secuencias derivadas de posición y semilla. La primera combina concentración forestal, pendiente y altitud. La competencia entre troncos se evalúa dentro de cada lote. Un par de árboles de regiones vecinas puede quedar más cerca del radio de competencia. La calzada mantiene la misma exclusión global.

La segunda secuencia produce hierba corta y seca, flores crema y amarillas, helechos, piedra, hojarasca y ramitas. El campo floral se muestrea desplazado para no repetir exactamente la máscara de pasto. Modificar proporciones con F8. Baja, media y alta multiplican los candidatos secundarios por 0,57, 1 y 1,48. No se instancian nodos por hoja. Cada grupo comparte su malla y material, con variación RGB en INSTANCE_CUSTOM. Se conservan las mallas al regenerar. No se intercambian modelos por distancia durante el zoom.

El viento recibe tiempo de simulación, vector, velocidad e intensidad. Los ramilletes usan oscilación corta y las hierbas flexión en función de su altura local, con respuesta distinta por especie. Piedra y madera permanecen quietas. La posición mundial desincroniza las fases. La pausa congela el reloj. Probar intensidad 0 frente a 0,52 antes de aumentar ráfagas.
