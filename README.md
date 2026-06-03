# Fluent Bit Docker Lab

Laboratorio local para aprender Fluent Bit paso a paso usando Docker. La idea es que puedas tocar parsers, inputs, filtros, condiciones, tags y outputs sin instalar Fluent Bit en tu maquina y sin llenar tu disco de logs.

Todo lo que genera el laboratorio vive en volumenes Docker:

- `lab-input-logs`: logs crudos generados por la app simulada.
- `lab-output-logs`: logs procesados por Fluent Bit.
- `fluent-bit-state`: offsets del input `tail` y estado interno.

La carpeta `tmp/` existe solo para pruebas locales y esta ignorada por Git.

## Que vas a aprender

En este lab vas a practicar el flujo basico de Fluent Bit:

1. Leer logs desde archivos con `tail`.
2. Convertir texto plano, JSON y access logs en eventos estructurados con parsers.
3. Filtrar ruido con `grep`.
4. Enriquecer eventos con `modify`.
5. Aplicar condiciones, por ejemplo solo a `error` o `critical`.
6. Crear nuevas rutas de eventos con `rewrite_tag`.
7. Enviar resultados a consola y a archivos internos con outputs.
8. Validar cambios antes de reiniciar el agente.

Al final deberias poder mirar un log crudo, entender como Fluent Bit lo transforma y cambiar la configuracion con confianza.

## Arquitectura

El laboratorio levanta dos contenedores:

- `log-generator`: contenedor Alpine que prepara los archivos en `/var/log/lab`. Por defecto no escribe logs automaticos; queda esperando logs manuales.
- `fluent-bit`: agente oficial que lee esos archivos, los procesa y escribe la salida.

Flujo general:

```text
log-generator
  -> /var/log/lab/app.log
  -> /var/log/lab/events.ndjson
  -> /var/log/lab/access.log
  -> /var/log/lab/manual.log

fluent-bit
  -> inputs tail
  -> parsers
  -> filters
  -> rewrite_tag
  -> stdout
  -> /var/log/lab-output/processed.jsonl
  -> /var/log/lab-output/alerts.jsonl
```

`generator/Dockerfile` queda como referencia opcional si quieres empaquetar el generador. El `docker-compose.yml` usa Alpine directo para no depender de `buildx`.

El modo recomendado es partir sin logs automaticos. Asi ves exactamente que pasa cuando inyectas un evento manual. Cuando quieras ruido continuo para practicar filtros, activas el stream con `make auto-on` o partes directamente con `make up-auto`.

## Antes de partir

Revisa que tienes Docker y Compose disponibles:

```bash
make doctor
```

Deberias ver algo parecido a:

```text
Checking Docker...
Docker version ...
Docker Compose version ...
OK: local tools are available.
```

Tambien puedes ver todos los comandos disponibles:

```bash
make help
```

Este lab usa `make` como una pequena CLI local. La forma general es:

```bash
make <comando> VARIABLE=valor
```

Ejemplo:

```bash
make add LEVEL=critical SERVICE=payments MESSAGE="manual outage"
```

## Paso 1: Validar la configuracion

Antes de levantar todo, valida que Fluent Bit puede leer la configuracion:

```bash
make validate
```

Que aprendes aqui:

- Fluent Bit puede probar una configuracion sin ejecutar el pipeline completo.
- Es buena practica validar antes de reiniciar el agente.
- Si rompes un YAML, este comando deberia fallar y mostrarte el problema.

Que deberias ver:

```text
Fluent Bit v...
configuration test is successful
```

Si `make validate` crea volumenes Docker durante la prueba, puedes limpiarlos despues con:

```bash
make reset
```

## Paso 2: Levantar el laboratorio sin logs automaticos

Arranca los contenedores en segundo plano:

```bash
make up
```

Si quieres empezar desde cero absoluto, borrando volumenes anteriores antes de levantar:

```bash
make fresh
```

Luego revisa el estado:

```bash
make status
```

Que aprendes aqui:

- `log-generator` crea los archivos de log, pero no escribe eventos automaticos por defecto.
- `fluent-bit` actua como agente recolector.
- Ambos comparten volumenes Docker, no carpetas de logs de tu maquina.

Que deberias ver:

```text
fluent-bit-lab-agent       Up
fluent-bit-lab-generator   Up
```

Confirma que el generador esta en modo espera:

```bash
make logs-generator
```

Que deberias ver:

```text
Automatic log generation disabled. Waiting for manual logs in /var/log/lab
```

Deten la vista con `Ctrl+C`. El contenedor sigue vivo.

## Paso 3: Confirmar que Fluent Bit esta esperando eventos

Sigue la salida del agente:

```bash
make logs-agent
```

Deten la vista con `Ctrl+C`. Eso no apaga el laboratorio; solo deja de seguir los logs.

Que aprendes aqui:

- Fluent Bit puede estar corriendo aunque aun no haya eventos.
- El input `tail` queda mirando archivos vacios hasta que llegue contenido.
- Partir silencioso hace mas facil entender el efecto de cada log que inyectas.

Que deberias ver:

- Mensajes de arranque de Fluent Bit.
- Lineas indicando que `tail` esta observando archivos como `/var/log/lab/manual.log`.
- Todavia no deberias ver eventos JSON de negocio hasta inyectar logs o activar el generador automatico.

## Paso 4: Inyectar logs manuales

Agrega un log manual al archivo `manual.log`:

```bash
make add LEVEL=info SERVICE=auth MESSAGE="manual login ok"
```

Ahora agrega uno que dispare una alerta:

```bash
make add LEVEL=critical SERVICE=payments MESSAGE="manual payment outage"
```

Tambien tienes atajos:

```bash
make critical MESSAGE="database unavailable"
make warn MESSAGE="catalog response is slow"
```

Que aprendes aqui:

- Puedes probar filtros sin depender del generador automatico.
- `LEVEL=critical` y `LEVEL=error` activan la condicion de alerta.
- `manual.log` usa el mismo parser que `app.log`.
- Cada evento entra con un tag como `lab.app`, `lab.json` o `lab.access`.
- Fluent Bit imprime eventos procesados en formato JSON.
- Los eventos `error` y `critical` aparecen dos veces: una como evento normal y otra como alerta creada por `rewrite_tag`.

Observa los logs del agente:

```bash
make logs-agent
```

Que deberias ver:

```json
{"level":"info","service":"auth","username":"lab-user","message":"manual login ok","stream":"processed"}
{"level":"critical","service":"payments","alert":"true","priority":"high","stream":"alerts"}
```

No todos los campos aparecen en todos los eventos. Por ejemplo, los access logs tienen `method`, `path` y `status`, pero no tienen `level`.

## Paso 5: Mirar los archivos de salida

Fluent Bit tambien escribe resultados dentro del volumen Docker `lab-output-logs`. Para inspeccionarlos:

```bash
make output LINES=10
```

Que aprendes aqui:

- `stdout` sirve para mirar en vivo.
- `file` sirve para persistir la salida procesada.
- Puedes separar flujos: eventos normales en `processed.jsonl`, alertas en `alerts.jsonl`.

Que deberias ver:

```text
== /var/log/lab-output/processed.jsonl ==
...

== /var/log/lab-output/alerts.jsonl ==
...
```

`processed.jsonl` contiene eventos con:

```json
"stream":"processed"
```

`alerts.jsonl` contiene eventos con:

```json
"stream":"alerts"
```

Comprueba el resultado de los logs manuales:

```bash
make output LINES=20
```

Que deberias ver:

- El log `info` queda en `processed.jsonl`.
- El log `critical` queda en `processed.jsonl` y tambien en `alerts.jsonl`.
- El evento de alerta incluye `alert=true`, `priority=high` y `stream=alerts`.

## Paso 6: Activar logs automaticos cuando quieras ruido continuo

Cuando ya entiendas el flujo manual, puedes activar el generador continuo:

```bash
make auto-on
```

Para generar mas rapido:

```bash
make auto-on LOG_INTERVAL_SECONDS=1
```

Tambien puedes partir el lab directamente con logs automaticos:

```bash
make up-auto
```

Si quieres partir desde cero absoluto con logs automaticos:

```bash
make fresh-auto LOG_INTERVAL_SECONDS=1
```

O usar una flag sobre `make up`:

```bash
make up AUTO_GENERATE_LOGS=true LOG_INTERVAL_SECONDS=1
```

Que aprendes aqui:

- El mismo pipeline puede trabajar con eventos manuales o con flujo continuo.
- `LOG_INTERVAL_SECONDS` controla cada cuantos segundos se generan eventos.
- Al recrear `log-generator`, los volumenes se mantienen; no se borra la salida.

Que deberias ver:

```bash
make logs-generator
```

```text
Automatic log generation enabled in /var/log/lab every 1s
```

Y en Fluent Bit:

```bash
make logs-agent
```

Deberias empezar a ver eventos `info`, `warn`, `debug`, `error`, `critical` y access logs.

Para apagar solo los logs automaticos y seguir usando logs manuales:

```bash
make auto-off
```

## Paso 7: Entender los archivos importantes

Entrada principal:

```text
fluent-bit.yaml
```

Este archivo no tiene todo el pipeline dentro. Solo define servicio e incluye modulos:

```yaml
includes:
  - fluent-bit/parsers.yaml
  - fluent-bit/inputs.yaml
  - fluent-bit/filters.yaml
  - fluent-bit/outputs.yaml
  - fluent-bit/playground.yaml
```

Modulos del laboratorio:

- `fluent-bit/parsers.yaml`: define como convertir logs crudos en campos.
- `fluent-bit/inputs.yaml`: define que archivos leer con `tail`.
- `fluent-bit/filters.yaml`: define filtros, enriquecimiento y condiciones.
- `fluent-bit/outputs.yaml`: define donde enviar los eventos.
- `fluent-bit/playground.yaml`: zona segura para experimentos temporales.

Despues de editar cualquier YAML:

```bash
make validate
make restart-agent
```

## Paso 8: Leer el pipeline actual

El pipeline actual hace esto:

1. Lee `app.log` con tag `lab.app` y parser `lab_app_kv`.
2. Lee `events.ndjson` con tag `lab.json` y parser JSON.
3. Lee `manual.log` con tag `lab.manual` y parser `lab_app_kv`.
4. Lee `access.log` con tag `lab.access` y parser `lab_access`.
5. Elimina eventos cuyo `message` contiene `healthcheck`.
6. Elimina access logs con `path=/health`.
7. Agrega metadatos: `lab`, `environment`, `team`, `stream`.
8. Renombra `user` a `username`.
9. Copia `service` a `source_service`.
10. Si `level` es `error` o `critical`, agrega `alert=true` y `priority=high`.
11. Duplica esos eventos como `alerts.<tag-original>`.
12. Marca los duplicados con `stream=alerts`.
13. Escribe eventos normales y alertas en consola y archivos.

Esta parte es clave: `rewrite_tag` no reemplaza el evento original. Lo duplica y crea una nueva ruta. Por eso un `critical` puede aparecer como `stream=processed` y tambien como `stream=alerts`.

## Ejercicio 1: Filtrar solo eventos critical

Objetivo: aprender a reducir volumen con `grep`.

Edita `fluent-bit/playground.yaml` y dejalo asi:

```yaml
pipeline:
  inputs: []
  filters:
    - name: grep
      match: lab.*
      regex: level critical
  outputs: []
```

Valida y reinicia:

```bash
make validate
make restart-agent
```

Genera eventos de prueba:

```bash
make add LEVEL=critical SERVICE=payments MESSAGE="critical should pass"
make add LEVEL=info SERVICE=auth MESSAGE="info should be filtered"
```

Observa:

```bash
make logs-agent
```

Que deberias ver:

- En la ruta `lab.*` siguen apareciendo eventos `critical`.
- Los eventos `info`, `warn`, `debug` y `error` dejan de pasar por `lab.*`.
- En la ruta `alerts.*` podrias seguir viendo alertas de `error` y `critical`, porque `rewrite_tag` ya corrio en la configuracion base antes del filtro experimental.

Este ejercicio muestra algo importante: el orden de los filtros importa. Si quieres evitar que `error` genere alertas, debes cambiar la regla de `rewrite_tag` en `fluent-bit/filters.yaml`, no solo filtrar despues en `playground.yaml`.

Para volver al estado base, deja `playground.yaml` asi:

```yaml
pipeline:
  inputs: []
  filters: []
  outputs: []
```

Luego:

```bash
make validate
make restart-agent
```

## Ejercicio 2: Enriquecer todos los eventos

Objetivo: aprender a sumar metadata sin modificar la app.

En `fluent-bit/playground.yaml`:

```yaml
pipeline:
  inputs: []
  filters:
    - name: modify
      match: lab.*
      Add:
        - owner platform
        - region local
  outputs: []
```

Valida, reinicia y mira salida:

```bash
make validate
make restart-agent
make add LEVEL=info SERVICE=auth MESSAGE="metadata test"
make output LINES=10
```

Que deberias ver:

```json
"owner":"platform"
"region":"local"
```

Que aprendes:

- Puedes enriquecer eventos para que sean mas faciles de buscar.
- La app no tuvo que cambiar nada.
- Este patron se usa mucho para agregar `environment`, `team`, `region`, `cluster` o `service`.

## Ejercicio 3: Cambiar una condicion de alerta

Objetivo: entender condiciones en filtros.

En este laboratorio hay dos partes relacionadas con alertas:

- El filtro `modify` agrega campos como `alert=true` y `priority=high`.
- El filtro `rewrite_tag` duplica eventos y los manda a la ruta `alerts.*`.

Para cambiar el criterio completo de alerta, debes cambiar ambas reglas.

Abre `fluent-bit/filters.yaml` y busca esta condicion:

```yaml
Condition: Key_Value_Matches level ^(error|critical)$
```

Cambia temporalmente a:

```yaml
Condition: Key_Value_Matches service ^payments$
```

Ahora busca esta regla:

```yaml
rule: '$level ^(error|critical)$ alerts.$TAG true'
```

Cambia temporalmente a:

```yaml
rule: '$service ^payments$ alerts.$TAG true'
```

Valida y reinicia:

```bash
make validate
make restart-agent
```

Inyecta logs:

```bash
make add LEVEL=info SERVICE=payments MESSAGE="payment info should be marked"
make add LEVEL=critical SERVICE=auth MESSAGE="auth critical should not match service condition"
```

Que deberias ver:

- El evento `SERVICE=payments` recibe `alert=true` aunque sea `info`.
- El evento `SERVICE=payments` tambien aparece en `alerts.jsonl`.
- El evento `SERVICE=auth` no recibe `alert=true` y no deberia aparecer como alerta por esta regla.

Importante: vuelve a dejar la condicion y la regla originales al terminar:

```yaml
Condition: Key_Value_Matches level ^(error|critical)$
rule: '$level ^(error|critical)$ alerts.$TAG true'
```

Luego:

```bash
make validate
make restart-agent
```

## Ejercicio 4: Agregar un nuevo output temporal

Objetivo: practicar enrutamiento por tags.

En `fluent-bit/playground.yaml`, agrega un output que imprima solo alertas:

```yaml
pipeline:
  inputs: []
  filters: []
  outputs:
    - name: stdout
      match: alerts.*
      format: json_lines
```

Valida y reinicia:

```bash
make validate
make restart-agent
```

Luego dispara una alerta:

```bash
make critical MESSAGE="checkout is down"
make logs-agent
```

Que deberias ver:

- Las alertas aparecen por la salida base.
- Tambien aparecen por el output temporal.

Que aprendes:

- `match` decide que tags llegan a cada output.
- `lab.*` y `alerts.*` son rutas distintas.
- Puedes probar outputs en `playground.yaml` sin tocar la configuracion base.

## Ejercicio 5: Agregar una nueva entrada

Objetivo: aprender como se agrega una nueva fuente de logs.

En Fluent Bit, agregar una entrada implica tres preguntas:

1. Que archivo voy a leer.
2. Que tag tendran esos eventos.
3. Que parser necesitan.

Ejemplo conceptual para `fluent-bit/inputs.yaml`:

```yaml
- name: tail
  tag: lab.extra
  path: /var/log/lab/extra.log
  parser: lab_app_kv
  read_from_head: true
  db: /tmp/fluent-bit-lab/extra-tail.db
```

Para que ese archivo tenga contenido, tambien tendrias que hacer que el generador escriba `/var/log/lab/extra.log` o inyectarlo desde un contenedor. Lo importante del ejercicio es entender la estructura:

- `path` apunta al archivo.
- `tag` define la ruta del evento.
- `parser` transforma el contenido.
- `db` guarda el offset para no releer todo cada vez.

## Comandos utiles de la CLI

```bash
make help
```

Muestra comandos disponibles.

```bash
make examples
```

Muestra ejemplos listos para copiar.

```bash
make up
```

Levanta el laboratorio en segundo plano sin logs automaticos.

```bash
make fresh
```

Limpia volumenes anteriores y levanta el laboratorio sin logs automaticos.

```bash
make up AUTO_GENERATE_LOGS=true LOG_INTERVAL_SECONDS=1
```

Levanta el laboratorio con logs automaticos usando flags.

```bash
make up-auto LOG_INTERVAL_SECONDS=1
```

Levanta el laboratorio con logs automaticos usando el atajo de la CLI.

```bash
make fresh-auto LOG_INTERVAL_SECONDS=1
```

Limpia volumenes anteriores y levanta el laboratorio con logs automaticos.

```bash
make dev
```

Levanta el laboratorio en primer plano sin logs automaticos.

```bash
make dev-auto
```

Levanta el laboratorio en primer plano con logs automaticos.

```bash
make auto-on
```

Activa logs automaticos recreando solo `log-generator`.

```bash
make auto-off
```

Apaga logs automaticos recreando solo `log-generator`. Los logs manuales siguen funcionando.

```bash
make logs-agent
```

Sigue solo la salida de Fluent Bit.

```bash
make output LINES=20
```

Muestra los ultimos eventos procesados y alertas.

```bash
make metrics
```

Consulta metricas del agente en `http://localhost:2020/api/v1/metrics`.

```bash
make reset
```

Apaga todo y borra volumenes Docker del lab.

## Limpieza

Cuando termines:

```bash
make reset
```

Esto ejecuta:

```bash
docker compose down -v --remove-orphans
```

Tambien limpia archivos temporales en `tmp/`.

Resultado esperado:

- No quedan contenedores del lab corriendo.
- No quedan volumenes Docker del lab.
- No quedan logs generados en tu workspace.

## Troubleshooting

Si `make output` dice que no hay salida:

- Si partiste con `make up`, eso es normal hasta que generes eventos.
- Ejecuta `make logs-agent` para ver si Fluent Bit esta vivo.
- Inyecta un evento manual con `make critical MESSAGE="test alert"`.
- O activa el generador continuo con `make auto-on`.

Si cambias YAML y algo falla:

- Ejecuta `make validate`.
- Revisa indentacion YAML.
- Deshaz el cambio en `playground.yaml` primero, porque es la zona experimental.

Si Docker queda con recursos del lab:

```bash
make reset
```

Si quieres ver la configuracion final renderizada por Compose:

```bash
make config
```

## Referencias

- YAML configuration: https://docs.fluentbit.io/manual/administration/configuring-fluent-bit/yaml
- Pipeline: https://docs.fluentbit.io/manual/administration/configuring-fluent-bit/yaml/pipeline-section
- Parsers: https://docs.fluentbit.io/manual/administration/configuring-fluent-bit/yaml/parsers-section
- Grep filter: https://docs.fluentbit.io/manual/data-pipeline/filters/grep
- Modify filter: https://docs.fluentbit.io/manual/data-pipeline/filters/modify
- Rewrite tag: https://docs.fluentbit.io/manual/data-pipeline/filters/rewrite-tag
