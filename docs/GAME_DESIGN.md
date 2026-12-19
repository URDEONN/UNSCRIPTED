# UNSCRIPTED · diseño del juego

**Visión a largo plazo.** Sandbox de sociedad autónoma para un jugador en PC, con estrategia y supervivencia. La partida debe funcionar sin conexión ni servicios de IA. En Sprint 01 se puede observar el entorno rural y su circulación. Todavía no hay sociedad ni guardado de partida.

## Principio causal

Las personas toman decisiones locales según sus necesidades, su información y sus recursos. Los sistemas intercambian hechos con fecha, origen y afectados. Por ejemplo, una carretera cortada retrasa el reparto, reduce la oferta, cambia los precios y altera las rutas de trabajo. La recuperación depende de decisiones posteriores, inventarios y reparaciones. Una herramienta de inspección deberá poder explicar cómo se llegó al resultado.

## Modos futuros

- **Observador** con cámara libre, seguimiento, control temporal, estadísticas, mapas de calor e inspección de ciudadanos, edificios, vehículos y demografía.
- **Intervención** para modificar clima, recursos, infraestructura y condiciones sociales, construir, destruir y disparar sucesos registrados.
- **Control individual** para asumir un ciudadano, conducir, recorrer interiores, comerciar y participar en los mismos acontecimientos. Al salir se devuelve la autoridad al agente.

## Sistemas previstos en una sola partida

|Dominio|Estado persistente e interacciones|
|---|---|
|Ciudadanos|ID, nombre, edad, personalidad, familia, vínculos, oficio, propiedades, dinero, salud, necesidades físicas y emocionales. Las rutinas se adaptan a recuerdos y oportunidades.|
|Sociedad|Familias y comunidades, migración, cooperación, conflictos, demografía y patrones colectivos derivados de vínculos individuales.|
|Economía|Salarios, empleo, producción, consumo, existencias, compraventas, escasez, precios por oferta y demanda y transporte de mercancías.|
|Transporte|Vehículos particulares, transporte público, reparto y emergencias. Red de vías, cruces, aparcamiento, tráfico, congestión y accidentes.|
|Infraestructura|Vivienda, industrias, supermercados, hospitales, policía y bomberos consumen agua, energía, combustible y comunicaciones.|
|Naturaleza|Crecimiento vegetal, animales, clima, día y noche, estaciones y sucesión ecológica en zonas abandonadas.|
|Sucesos|Apagones, crisis, incendios, inundaciones, desastres, conflictos territoriales y epidemias ficticias abstractas. Colapso, abandono, reconstrucción y recuperación tienen condiciones verificables.|

Una semilla, los parámetros iniciales y el historial de intervenciones permitirán comparar escenarios. Avance sin intervención durante una sesión, reanudación de partidas guardadas y posible avance con la aplicación cerrada son decisiones diferentes. Este último queda por definir.
