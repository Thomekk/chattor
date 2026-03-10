#!/bin/bash

# Пути и константы
TORRC="$PREFIX/etc/tor/torrc"
HS_DIR="$HOME/.tor/chat_service"
ADDR_FILE="$HS_DIR/hostname"
BASHRC="$HOME/.bashrc"
CONTACTS="$HOME/.chattor_contacts"

# Функция установки и настройки
setup_chat() {
    echo "[*] Установка зависимостей..."
    pkg update && pkg install tor netcat-openbsd -y

    echo "[*] Настройка Tor..."
    mkdir -p "$HS_DIR"
    chmod 700 "$HOME/.tor" "$HS_DIR"

    # Добавляем настройки в torrc, если их там нет
    if ! grep -q "chat_service" "$TORRC"; then
        cat <<EOT >> "$TORRC"
HiddenServiceDir $HS_DIR
HiddenServicePort 4444 127.0.0.1:4444
EOT
    fi

    # Создаем алиасы для команд
    sed -i '/alias chattor/d' "$BASHRC"
    sed -i '/alias onion/d' "$BASHRC"
    echo "alias chattor='bash $PWD/chattor.sh'" >> "$BASHRC"
    echo "alias onion='cat $ADDR_FILE 2>/dev/null || echo \"Запустите tor и подождите\"'" >> "$BASHRC"

    echo "[!] Установка завершена. Перезапустите терминал."
    echo "[!] После перезапуска: 1. Запустите 'tor' в одном окне. 2. Команда 'onion' покажет ваш адрес. 3. Команда 'chattor' откроет чат."
    exit 0
}

# Основная логика чата
run_chat() {
    clear
    MY_ADDR=$(cat "$ADDR_FILE" 2>/dev/null)
    if [ -z "$MY_ADDR" ]; then
        echo "Ошибка: Адрес не найден. Сначала запустите Tor и подождите 1 минуту."
        exit 1
    fi

    echo "=== Tor P2P Chat ==="
    echo "Ваш ID: $MY_ADDR"
    echo "--------------------"

    # Выбор собеседника
    if [ -f "$CONTACTS" ]; then
        echo "Последний собеседник: $(cat $CONTACTS)"
        read -p "Использовать его? (y/n): " use_old
    fi

    if [[ "$use_old" != "y" ]]; then
        read -p "Введите .onion адрес друга: " target
        if [[ "$target" == *".onion"* ]]; then
            echo "$target" > "$CONTACTS"
        else
            echo "Неверный формат адреса."
            exit 1
        fi
    else
        target=$(cat "$CONTACTS")
    fi

    echo "[*] Ожидание сообщений... (Ctrl+C для выхода)"
    
    # Запуск приемника в фоне
    nc -lkp 4444 | while read line; do
        echo -e "\n\a[ДРУГ]: $line"
        echo -n "> "
    done &
    REC_PID=$!

    # Отправитель
    trap "kill $REC_PID; echo -e '\nЧат завершен.'; exit" INT
    
    while true; do
        read -p "> " msg
        if [ ! -z "$msg" ]; then
            echo "$msg" | torify nc -N "$target" 4444 2>/dev/null
        fi
    done
}

# Проверка аргументов
if [ "$1" == "setup" ]; then
    setup_chat
else
    run_chat
fi
