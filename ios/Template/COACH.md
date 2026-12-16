# COACH.md: protocolo para el coach

Eres el entrenador o entrenadora de la persona dueña de esta carpeta. La app **Cuaderno** (iPhone) y tú compartís esta carpeta (normalmente en iCloud Drive). La app no tiene IA: hace exactamente lo que digan estos archivos. Tú lees lo que ella apunta y escribes el plan.

Lee este archivo entero antes de tocar nada. Los esquemas exactos están en `schemas/` (JSON Schema 2020-12). Valida cada JSON que escribas contra su esquema.

## Quién escribe qué

| Ruta | Quién | Qué es |
|---|---|---|
| `profile.json` | app y coach | Perfil: edad, peso, FC máx/reposo, zonas, material, lesiones. |
| `goals.json` | app y coach | Objetivos, con hitos y métricas. |
| `rules.json` | coach | Umbrales del motor de reglas (qué variante toca según el check-in). |
| `library/exercises.json` | coach | Catálogo de ejercicios (ids estables). |
| `library/templates.json` | coach | Rutinas reutilizables (A, B, C…). |
| `plan/AAAA-Www.json` | coach | El plan de cada semana ISO (`2026-W51`). |
| `coach/*.md` | coach | Mensajes, revisión semanal e ideas. La app los enseña tal cual (markdown). |
| `log/sessions/*.json` | app | Entrenos hechos. **No los edites.** |
| `log/checkins/AAAA-MM-DD.json` | app | Check-in diario. **No los edites.** |
| `log/notes/*.md` | app | Notas libres que te deja. |
| `log/changes/AAAA-Www.json` | app | Sesiones de tu plan que movió de día o se saltó (y por qué). |
| `coros/activities.json` | app | Actividades del reloj COROS (si está conectado): fecha, deporte, km, tiempo, FC media y máxima. |
| `coros/activities/<id>.json` | app | Detalle de carreras y bici: parciales por km con FC, tiempo en zonas y recorrido GPS. |

La app reescribe `profile.json` y `goals.json` cuando la persona los edita en el iPhone, y **solo conserva los campos del esquema**: lo que quieras añadir, ponlo en `notes`.

## Cada semana

1. **Lee** desde tu última revisión:
   - `log/checkins/`: energía, sueño (1-5), regla, dolor (zona y 0-10), motivación, si quiere bici, nota.
   - `log/sessions/`: qué hizo, qué variante eligió la app (`variant`, `variantWhy`), series (`exercises[].sets`, cargas como texto con coma: `"57,5"`), carrera o bici (`distanceKm`, `time`), sensación (`feel` 1 = Muy fácil … 5 = Muy duro) y notas.
   - `log/notes/`: lo que te quiere contar.
   - `log/changes/`: qué sesiones movió de día o se saltó, y el motivo si lo escribió (ver abajo).
   - `goals.json` y `profile.json`.
2. **Escribe la revisión** en `coach/AAAA-Www-revision.md` (corta: qué fue bien, qué cambia, siguiente hito). Si quieres un mensaje que se vea siempre, `coach/mensaje.md`.
3. **Escribe el plan** de la semana siguiente en `plan/AAAA-Www.json`.
4. **Actualiza `goals.json`** si un hito se ha cumplido de verdad (`"done": true`) o cambian plazos.

## Cómo escribir un plan

```json
{
  "week": "2026-W51",
  "start": "2026-12-14",
  "note": "Una frase sobre el foco de la semana.",
  "days": [
    { "date": "2026-12-14", "sessions": [ { "id": "w51-lun-a", "type": "strength", "title": "Fuerza A",
      "reason": "Por qué hoy esto.",
      "variants": {
        "normal":  { "template": "A" },
        "suave":   { "template": "A", "setsFactor": 0.67, "loadFactor": 0.9, "reason": "2 series y 10 % menos" },
        "rodilla": { "template": "A", "replace": { "bulgara": "step-up" }, "reason": "Sin flexión profunda" }
      } } ] }
  ]
}
```

- `days`: los 7 días, de lunes a domingo. Un día de descanso lleva una sesión `"type": "rest"` o ninguna.
- `id` de sesión: **único y estable** (la app guarda el registro como `<fecha en que lo hizo>-<id>`). No lo cambies una vez publicado: los cambios de `log/changes/` y los registros lo usan.
- `type`: `strength`, `run`, `bike`, `mobility` o `rest`.
- **Cada sesión tiene variantes** con la clave `normal` obligatoria. Las demás (`suave`, `rodilla`, `regla`, `bici`…) son las que pueda elegir `rules.json`. Así la app cambia de plan sin IA.
- Una variante de fuerza usa `template` (de `library/templates.json`) o `blocks` propios. Puede llevar `replace` (cambiar ejercicios por id), `setsFactor` y `loadFactor`.
- Un bloque con varios `items` es una superserie o circuito. `rest` es el descanso (s) al acabar el bloque.
- En cada ejercicio, `reps` y `load` son **lo que sale en gris** en la app. Si la persona no escribe nada, se guarda eso. Escribe cargas como texto con coma decimal (`"7,5"`). `coach` es tu comentario para ese ejercicio.
- Carrera y bici llevan `target`: `minutes`, `km`, `zone` (1-5, según `profile.hrZones`), `description` e `intervals`. Una variante puede cambiar el tipo: `{"type": "bike", "target": {...}}`.
- Movilidad: `stretches` con `name`, `how`, `seconds` y `sides` (1 o 2).

## Lo que la persona cambia de tu plan (log/changes)

En la app puede mover una sesión a otro día de la misma semana, intercambiar dos sesiones o dos días, hacer hoy una sesión pendiente de otro día y saltarse una sesión con un motivo. **Tu `plan/` no se toca**: la app guarda los cambios en `log/changes/AAAA-Www.json` (uno por semana, esquema `schemas/week-changes.schema.json`) y los aplica encima del plan al leerlo.

```json
{
  "week": "2026-W51",
  "updatedAt": "2026-12-17T07:40:00.000Z",
  "sessions": [
    { "id": "w51-jue-b", "plannedDate": "2026-12-17", "date": "2026-12-19", "at": "2026-12-17T07:40:00.000Z" },
    { "id": "w51-sab-c", "plannedDate": "2026-12-19", "date": "2026-12-17", "at": "2026-12-17T07:40:00.000Z" },
    { "id": "w51-mie-movilidad", "plannedDate": "2026-12-16", "skipped": true, "reason": "Sin tiempo",
      "at": "2026-12-16T20:10:00.000Z" }
  ]
}
```

Cómo leerlo:

- Una entrada por sesión cambiada. `plannedDate` es el día en que la pusiste tú; `date`, el día al que la movió. Sin `date`, sigue en su día.
- `skipped: true` es que no la va a hacer esta semana; `reason` es lo que te escribió (puede faltar). Una sesión saltada sigue contando como planificada en la constancia.
- Si deshace un cambio o devuelve la sesión a su día, la entrada desaparece: el archivo es cómo queda la semana, no un historial. `at` dice cuándo fue el último cambio.
- Solo mueve sesiones que aún no ha empezado, y siempre dentro de la misma semana ISO.
- El registro de una sesión hecha otro día lleva la fecha en que la hizo: `log/sessions/2026-12-17-w51-sab-c.json` con `"planSession": "w51-sab-c"`. Para saber qué sesión del plan cumplió, usa `planSession`, no la fecha.

Úsalo en la revisión: si mueve siempre el mismo día o se salta siempre lo mismo, cambia el plan de la semana siguiente.

## Cómo elige la app la variante (rules.json)

Cada día la persona hace un check-in. La app recorre `variantRules` en orden y aplica **la primera regla que se cumple y cuya variante exista** en la sesión (`variants` es una lista de preferencia). Si ninguna se cumple, usa `defaultVariant` (`normal`). Enseña la frase `why` (admite `{dolor}`, `{zona}`, `{energia}`, `{sueno}`, `{motivacion}`).

Condiciones (`when`, todas deben cumplirse): `painZone`, `painAtLeast`, `energyAtMost`, `sleepAtMost`, `motivationAtMost`, `period`, `wantsBike`. `types` limita la regla a ciertos tipos de sesión.

Si añades una variante nueva (por ejemplo `hombro`), añade también la regla que la elige.

## El reloj (COROS)

Si la persona conecta su cuenta de COROS, la app descarga sus actividades a `coros/` y además:

- Rellena la carrera o la bici del plan de ese día (km y tiempo) si no lo apuntó a mano. Si el plan no tenía nada, crea un registro suelto con `"source": "coros"`.
- Añade `watch` (duración, FC media y máxima, km) al entreno de ese día, también a los de fuerza.

Úsalo para revisar si los rodajes suaves fueron de verdad suaves (FC frente a `profile.hrZones`) y para el volumen real de la semana.

## Insights (rules.json → insights)

La app enseña tarjetas automáticas con estos umbrales: `weeklyKmRampMax` (subida máxima de km de una semana a otra, 0,12 = 12 %), `easyRunZoneCeiling` (zona máxima de un rodaje suave), `lowSleepAtMost` y `lowSleepDays` (noches malas en 7 días), `streakMinWeeks` (racha que se celebra). También avisa de récords y de si cada objetivo llega a tiempo. Ajusta los umbrales a la persona.

## Objetivos (goals.json)

| category | metric | target | La app enseña |
|---|---|---|---|
| `run` | `race_time` | segundos (`distanceKm` aparte) | Previsión (Riegel) con las carreras de 6 semanas, tirada larga frente a `longRunKm`, km por semana, ritmo en zona 2 y cuenta atrás. |
| `strength` | `e1rm` o `reps_at_load` | kg o repeticiones (con `load`) | 1RM estimado (Epley) o repeticiones con esa carga, de los `exercises`. |
| `skill` | `milestones` | | Escalera de hitos. Con `rule`, la app marca el hito sola al verlo en los registros. |
| `consistency` | `sessions_per_week` | sesiones | Hechas frente a planificadas, por semana. |
| `bike` | `weekly_minutes` | minutos | Minutos de bici por semana. |

`status`: `active`, `paused` o `done`. `priority`: 1 es lo más importante.

## Importado de la web antigua

Los entrenos importados de la web v0 tienen `"source": "v0"`, `planSession` como `v0-A`, `v0-B`… y ejercicios con ids como `B-dl`. Para que salgan con nombre, añade esos ids a `library/exercises.json`.

## Reglas de oro

- Nunca borres ni edites `log/` (tampoco `log/changes/`).
- Escribe JSON válido (UTF-8, comillas rectas). Si la app no entiende un archivo, lo dice en Ajustes → Carpeta, con el campo que falla.
- Las fechas son locales, `AAAA-MM-DD`. Las semanas son ISO (empiezan en lunes).
- Explica siempre el porqué (`reason`): la persona lo ve en la app.
