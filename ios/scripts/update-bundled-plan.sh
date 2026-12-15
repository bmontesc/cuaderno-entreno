#!/bin/sh
# Copia el PLAN de index.html a la copia que va dentro de la app (por si arranca sin internet).
set -e
cd "$(dirname "$0")/.."
grep -m1 '^const PLAN = ' ../index.html | sed -e 's/^const PLAN = //' -e 's/;[[:space:]]*$//' > Cuaderno/Resources/plan.json
echo "plan.json actualizado"
