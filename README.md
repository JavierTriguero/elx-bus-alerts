# Bus Elche

App de iOS (SwiftUI) que muestra cuánto falta para que pasen los urbanos de Elche por una parada y te avisa cuando falten X minutos.

## Qué hace

- **Paradas**: buscador por nombre o número y favoritas con ⭐.
- **Parada**: próximos buses con línea, destino, minutos y ocupación. Se refresca cada 20 s.
- **Aviso**: tocas un bus, eliges el margen (1–30 min) y la app:
  - programa una **notificación local** que salta aunque la app esté cerrada;
  - arranca una **Live Activity** con la cuenta atrás en la pantalla de bloqueo y la Dynamic Island;
  - recalcula la hora de llegada cada 30 s con la app abierta, y cuando iOS la despierta en segundo plano.
- **Widget** (pequeño y mediano): eliges la parada y, si quieres, una línea concreta.

## De dónde salen los datos

No hay una API oficial pública. La app usa la de [ElxBus](https://elxbus.com), un proyecto independiente que muestra los tiempos de la app oficial Movilidad Elx:

| Endpoint | Cuerpo | Devuelve |
|---|---|---|
| `POST https://elxbus.com/api/getBusStops` | `{}` | `data[].stops[]` → `id, label, name, lat, lon` |
| `POST https://elxbus.com/api/getStopEstimations` | `{"id":"1"}` | `data.estimations[]` → `lineLabel, destination, arrivalTime ("6 min"), color, occupancy` |

Si un día deja de funcionar, todo el acceso a datos está en `Shared/ElxBusAPI.swift`.

## Limitaciones de iOS

- En segundo plano, iOS decide cuándo despierta la app (normalmente cada 15 min o más), así que el aviso se programa con la última estimación. Si el bus se retrasa mucho con la app cerrada, la notificación puede llegar algo antes de tiempo. Con la app abierta se ajusta continuamente.
- Lo mismo pasa con el widget: la cuenta atrás avanza sola, pero los datos se refrescan cuando iOS quiere.
- Para que la Live Activity se actualice con la app cerrada haría falta un servidor propio que envíe push por APNs, y eso necesita la cuenta de desarrollador de pago.

## Compilar sin Mac

1. Crea un repositorio en GitHub y sube esta carpeta.
2. En **Actions**, el workflow *Build iOS* se lanza solo con cada push a `main` (o a mano con *Run workflow*). Usa un Mac de GitHub, genera el proyecto con XcodeGen y compila.
3. Descarga el artefacto **BusElx-ipa** y descomprímelo para sacar `BusElx.ipa`.
4. Instálalo con [Sideloadly](https://sideloadly.io) desde Windows: conecta el iPhone por cable, arrastra el `.ipa` y entra con tu Apple ID.
5. En el iPhone: Ajustes → General → VPN y gestión de dispositivos → confía en tu Apple ID. En iOS 16 o posterior, activa también el *Modo desarrollador* (Ajustes → Privacidad y seguridad).

Con un Apple ID gratuito, la app caduca a los **7 días** y hay que reinstalarla, cosa que Sideloadly puede hacer automáticamente. Con la cuenta de desarrollador (99 €/año) se puede publicar en TestFlight desde el propio workflow y dura 90 días.

## Compilar con Mac

```bash
brew install xcodegen
xcodegen generate
open BusElx.xcodeproj
```

Elige tu equipo en *Signing & Capabilities* para los dos targets y ejecuta en tu iPhone.

## Estructura

```
project.yml                  # definición del proyecto (XcodeGen)
Shared/                      # código común a la app y al widget
  Models.swift               # BusStop, Estimation y respuestas del servidor
  ElxBusAPI.swift            # llamadas HTTP y caché de paradas
  BusActivityAttributes.swift
  LineBadge.swift            # pastilla de línea con su color
BusElx/                      # app
  BusElxApp.swift            # entrada, tarea en segundo plano, delegate de notificaciones
  AlertManager.swift         # avisos: notificación, Live Activity y refresco
  Stores.swift               # paradas y favoritas
  Views/
BusElxWidget/                # widget y Live Activity
```
