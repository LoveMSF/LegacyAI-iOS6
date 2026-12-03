СБОРКА И УСТАНОВКА (в Ubuntu/WSL)

  cd ~/AIChat
  rm -f packages/*.deb
  make clean
  make package 2>&1 | grep -v "ld: warning"
  scp -O packages/*.deb iphone:/tmp/aichat.deb
  ssh iphone "dpkg -i /tmp/aichat.deb && su mobile -c uicache"

НАСТРОЙКА (в приложении, кнопка "Настр.")
  Прямой режим: впиши ключи, адрес Claude (если через прокси), поле "Сервер" оставь пустым.
  Режим через server.py: впиши в "Сервер" адрес http://IP:8000.
