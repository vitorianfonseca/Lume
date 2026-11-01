#!/bin/zsh
# Screenshots para o README e o site, em claro ou escuro, no simulador.
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
S=${S:-$(mktemp -d)}
DEV=692F120B-FEB3-4591-809D-B69DB61ABAFE
APP=com.vitoriafonseca.lume
mkdir -p $1
xcrun simctl ui $DEV appearance $2
xcrun simctl status_bar $DEV override --time 9:41 --batteryState charged --batteryLevel 100 --wifiBars 3 --cellularBars 4 2>/dev/null
for nome url extra in hoje lume://resumo - registar lume://registar - movimentos lume://movimentos - planear-orcamentos lume://planear - descobrir lume://descobrir - descobrir-apoios lume://descobrir/apoios - descobrir-irs lume://descobrir/irs -ligarIRS descobrir-recupera lume://descobrir/recupera - descobrir-casa lume://descobrir/casa - perfil lume://perfil - lumi-inicio lume://lumi - documentos lume://documentos -documentosDeExemplo plus lume://plus -; do
  xcrun simctl terminate $DEV $APP 2>/dev/null
  if [ $extra = - ]; then xcrun simctl launch $DEV $APP -abrir $url -semNotificacoes -AppleLanguages "(pt-PT)" -AppleLocale pt_PT >/dev/null
  else xcrun simctl launch $DEV $APP -abrir $url $extra -semNotificacoes -AppleLanguages "(pt-PT)" -AppleLocale pt_PT >/dev/null; fi
  sleep 7
  xcrun simctl io $DEV screenshot $1/$nome.png >/dev/null 2>&1
done
