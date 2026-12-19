# Cámara aérea

rendering/camera/aerea.gd mantiene foco lógico, velocidad, ángulo, giro, nivel y tamaño objetivo. La entrada se registra en InputMap mediante core/mandos.gd al iniciar la escena. El panel de laboratorio edita la proyección y la orientación. La tabla completa de controles está en [README](../README.md).

- WASD se normaliza con get_vector. Desplazamiento relativo al giro, con compensación de la inclinación. Mayús aumenta la rapidez y el botón central desplaza en proporción al tamaño en pantalla.
- R devuelve el origen, 50° hacia abajo, giro 0 y alto ortográfico de 54 m. Los otros niveles son 94, 26 y 12 m. El acercamiento y la aceleración usan respuesta exponencial en función de delta.
- Tab avanza por los IDs y después del último libera el seguimiento. Movimiento, arrastre y R permiten salir antes. La cámara puede cambiar mientras se pausa el tráfico.
- El foco se limita según el tamaño para ocultar los bordes del mundo. Al rotar, el cálculo en espacio de cámara ajusta solo las componentes visibles del foco al paso de un píxel interno. Las posiciones del mapa y los vehículos conservan precisión completa. La proyección se actualiza por cuadro, sin redondear vértices.

Las seis vistas cuadradas se guardan como comparisons/angulo_45.png hasta angulo_70.png. A 45° se leen más troncos, pero el primer plano tapa parte de la curva. A 50° se identifican los laterales y aún se aprecia profundidad. Entre 55° y 60° se despeja el carril próximo. A 65° y 70° domina el techo y se acortan los troncos en pantalla. Se conservó 50°. En zoom continuo y rotación quedan cambios de cobertura subpíxel propios del muestreo nearest.
