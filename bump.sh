#!/usr/bin/env bash
# bump.sh - релиз версии аддона: новая версия в addon.ltx, коммит "Publish release <версия>", тег v<версия> и push.
# Запускать из любого места: скрипт работает с репозиторием, в котором лежит сам.
#
#   ./bump.sh 1.2.0 ["заметки релиза"]       новая версия MAJOR.MINOR.PATCH
#   ./bump.sh major|minor|patch ["заметки"]   повысить соответствующую часть текущей версии
#   ./bump.sh ... --allow-dirty               коммитить и с незакоммиченными правками в дереве
#
# Тег аннотированный: его сообщение - заметки релиза (первая строка "breaks-saves" помечает версию, ломающую сейвы;
# см. .github/workflows/publish.yml). Коммит и тег уходят в origin, workflow publish упакует файлы тега в
# <id>-<версия>.zip и опубликует релиз. Каталог аддонов подхватывает релиз сам (раз в 15 минут), вручную ничего делать
# не нужно. Windows: запускать в Git Bash. В релиз попадает только закоммиченное.
set -euo pipefail

usage() {
  cat <<'EOF'
bump.sh - релиз версии аддона: новая версия в addon.ltx, коммит "Publish release <версия>", тег v<версия> и push.

  ./bump.sh 1.2.0 ["заметки релиза"]       новая версия MAJOR.MINOR.PATCH
  ./bump.sh major|minor|patch ["заметки"]   повысить соответствующую часть текущей версии
  ./bump.sh ... --allow-dirty               коммитить и с незакоммиченными правками в дереве

Заметки релиза становятся сообщением тега: первая строка "breaks-saves" помечает версию, ломающую сейвы.
EOF
}

die() {
  echo "bump.sh: $*" >&2
  exit 1
}

step() {
  echo "bump.sh: $*"
}

SPEC=""
NOTES=""
ALLOW_DIRTY=0
for arg in "$@"; do
  case "$arg" in
    -h | --help)
      usage
      exit 0
      ;;
    --allow-dirty)
      ALLOW_DIRTY=1
      ;;
    -*)
      die "неизвестный ключ: $arg (см. --help)"
      ;;
    *)
      if [ -z "$SPEC" ]; then
        SPEC="$arg"
      else
        NOTES="${NOTES:+$NOTES }$arg"
      fi
      ;;
  esac
done
if [ -z "$SPEC" ]; then
  usage >&2
  exit 1
fi

# скрипт лежит в корне репозитория аддона - работаем с ним из любого места
cd "$(dirname "$0")"
[ -f addon.ltx ] || die "рядом с bump.sh нет addon.ltx"
git rev-parse --git-dir >/dev/null 2>&1 || die "это не git-репозиторий"
git remote get-url origin >/dev/null 2>&1 || die "нет remote 'origin'"
BRANCH=$(git rev-parse --abbrev-ref HEAD)
[ "$BRANCH" != "HEAD" ] || die "репозиторий в состоянии detached HEAD - переключитесь на ветку"

CUR=$(sed -nE 's/^[[:space:]]*version[[:space:]]*=[[:space:]]*([0-9]+\.[0-9]+\.[0-9]+).*/\1/p' addon.ltx | head -n 1)
[ -n "$CUR" ] || die "в addon.ltx нет строки 'version = X.Y.Z'"
IFS=. read -r MA MI PA <<EOF
$CUR
EOF

case "$SPEC" in
  major)
    NEW="$((MA + 1)).0.0"
    ;;
  minor)
    NEW="$MA.$((MI + 1)).0"
    ;;
  patch)
    NEW="$MA.$MI.$((PA + 1))"
    ;;
  *)
    NEW="${SPEC#v}"
    [[ "$NEW" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] ||
      die "версия должна быть MAJOR.MINOR.PATCH или major|minor|patch, получено: $SPEC"
    ;;
esac
[ "$NEW" != "$CUR" ] || die "в addon.ltx уже стоит $CUR"
IFS=. read -r NMA NMI NPA <<EOF
$NEW
EOF
if [ "$((NMA * 1000000 + NMI * 1000 + NPA))" -lt "$((MA * 1000000 + MI * 1000 + PA))" ]; then
  echo "bump.sh: внимание: $NEW ниже текущей версии $CUR" >&2
fi
step "версия $CUR -> $NEW (команда: $SPEC)"

if [ "$ALLOW_DIRTY" -eq 0 ] && [ -n "$(git status --porcelain)" ]; then
  die "в дереве есть незакоммиченные правки: в релиз попадает только закоммиченное. Закоммитьте их (или git stash), либо запустите с --allow-dirty"
fi
step "дерево чисто, ветка $BRANCH"
git rev-parse -q --verify "refs/tags/v$NEW" >/dev/null && die "тег v$NEW уже есть локально"
step "проверяю, нет ли тега v$NEW в origin (сеть)..."
if git ls-remote --exit-code --tags origin "refs/tags/v$NEW" >/dev/null 2>&1; then
  die "тег v$NEW уже есть в origin"
fi
step "тег v$NEW свободен"

step "обновляю version в addon.ltx"
TMP=$(mktemp)
trap 'rm -f "$TMP"' EXIT
sed -E "s/^([[:space:]]*version[[:space:]]*=[[:space:]]*)[0-9]+\.[0-9]+\.[0-9]+/\1$NEW/" addon.ltx >"$TMP"
cat "$TMP" >addon.ltx # права файла остаются прежними
NOW=$(sed -nE 's/^[[:space:]]*version[[:space:]]*=[[:space:]]*([0-9]+\.[0-9]+\.[0-9]+).*/\1/p' addon.ltx | head -n 1)
[ "$NOW" = "$NEW" ] || die "addon.ltx не обновился: неожиданный формат строки version"

MSG="Publish release $NEW"
step "коммичу \"$MSG\""
git add -- addon.ltx
git commit -q -m "$MSG" -- addon.ltx
if [ -n "$NOTES" ]; then
  step "создаю тег v$NEW (заметки релиза: $NOTES)"
else
  step "создаю тег v$NEW (без заметок)"
fi
git tag -a "v$NEW" -m "${NOTES:-$MSG}"
step "отправляю в origin/$BRANCH: ветку и тег v$NEW (сеть, может занять несколько секунд)..."
git push -q origin "$BRANCH" "v$NEW"

step "готово: коммит $(git rev-parse --short HEAD), тег v$NEW - отправлено в origin/$BRANCH"
echo "Workflow publish упакует файлы тега и опубликует релиз v$NEW; каталог аддонов подхватит его сам (до ~15 минут)."
