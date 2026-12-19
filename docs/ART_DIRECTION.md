# Dirección artística

El objetivo del Sprint 01 es una vista aérea ortográfica e inclinada de un entorno rural tridimensional de pixel art semirrealista. El diagnóstico actual usa geometría de calibración. No fija la estética del mundo.

## Referencias y autoría

El 19-12-2026 el repositorio estaba vacío. Se crearon `references/environment`, `vehicles`, `characters`, `vfx` y `ui` bajo references. Ninguna contiene imágenes. Queda pendiente el contraste visual con las referencias del usuario. Defilade solo orienta el contraste entre entorno estilizado y VFX de mayor fidelidad. Producir material original, sin reproducir mapas, personajes, interfaces ni modelos ajenos.

## Guía para la primera prueba

- Una unidad equivale a un metro. Comparar ruedas, carriles y vegetación con siluetas humanas de escala conocida. Cuidar la lectura de vehículos pequeños a vista de pájaro.
- Ensayar una base de verdes bosque #354D3D y salvia #778654, paja #B8AB72, tierra #8D7053, asfalto #555C60 y luz #E6DDBB. Paleta propuesta, pendiente de validar. Reservar saturación para focos de atención.
- Distribuir árboles en grupos según suelo, humedad, exposición y pendiente. Alternar edad, densidad, claros, matorral y bordes. Variar troncos y copas reconocibles, evitar conos definitivos y repetición uniforme.
- Buscar relieve orgánico, cunetas, huellas del uso del terreno, hierba, flores y rocas a escala. Coordinar la carretera con el relieve.
- Sol legible, sombras coherentes y ambiente más frío. Profundidad atmosférica suave con bloom limitado, sin contornos negros dominantes. Interfaz mínima, independiente y ocultable.

## Aceptación posterior

Capturar dos giros y tres distancias, con y sin interfaz. Inspeccionar a escala 1:1 las siluetas, el sombreado y la relación entre píxel y objeto. Comparar fotogramas consecutivos al desplazar la cámara en diagonal, girarla y seguir un vehículo. Rechazar vibración de bordes estáticos, cambios bruscos de LOD, desenfoque, sombras desconectadas o repetición obvia. Archivar semilla, hora, configuración, captura y explicación de cualquier defecto.
