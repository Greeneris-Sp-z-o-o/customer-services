#!/bin/bash

# ===============================
# XDR CREEPER – Offensive Demo
# ===============================

clear

INTRO='
                                             :       ====:.-:..........                                 
                             .==:     =--+-+-:+ .. :=-+=--=.-          .                                 
                      :+=-  +-  .+=+--+   -====#-   +##= :+=+==+====++ +-                               
                -   :+:  .=-   ++ ===-==+=- +#=++++*- -*#===:          *.                               
              -= --+-   =- :+=  --+ -=*+####+*****- ++==-*#:=======+=-=======                            
            -+   =:   ++   +=.++:-==+:###-+##--=-------:--=##-      -=      =:::::::::::-+.             
          ++   +=            +==:+-**##+     *#*====------=:*##=+.+--+ ++    ==+++-.  -:                
 ==                            --++##+        *#*#========++=                                          
-+-#****************************-###=          +##+-=-+=====:+:=.=:==.+=:+=:+=-+=                       
 -===+==+================+-==- --###=        =##+*:=-=+: ==-=                                          
       *  =  ------------== -= -::- +###-  =##+*-+-=:=-=-=-                                            
       + =+                =----=-==:==##*##**:===-=--                       =                         
    ==:=-=--=:=-==.=-:=-==:=-==:=+=+=-==*#**-========:-=:  -+   :=   -+  -*:=-                        
                   =+=+===+-     =-  =-+- -=-+-==-=-    =.=-  :=: ==*: :+:+-                          
                           .====-    +- =-  =:  =:+-=-  +-+  +-      .+:.                            
                                      :+   -=:-=      +=   --                                          
                                             -  =+                     
'

echo "$INTRO"
echo -e "\n\033[1;32m__  ______  ____     ____ ____  _____ _____ ____  _____ ____  \033[0m"
echo -e "\033[1;32m\ \/ /  _ \|  _ \   / ___|  _ \| ____| ____|  _ \| ____|  _ \ \033[0m"
echo -e "\033[1;32m\   /| | | | |_) | | |   | |_) |  _| |  _| | |_) |  _| | |_) |\033[0m"
echo -e "\033[1;32m/  \| |_| |  _ <  | |___|  _ <| |___| |___|  __/| |___|  _ <\033[0m"
echo -e "\033[1;32m/_/\_\____/|_| \_\  \____|_| \_\_____|_____|_|   |_____|_| \_\ \033[0m"

echo
echo "Author  : Daniel Budyn"
echo "Contact : daniel.budyn@greeneris.com"
echo "Company : Greeneris"
echo
sleep 4

# ===============================
# CONFIG & VALIDATION
# ===============================

# Auto-detect subnet or use fallback
SUBNET=$(ip route | grep -v default | grep -oP '(?<=src )\S+' | head -1 | sed 's/\.[0-9]*$/\.0\/24/')
if [ -z "$SUBNET" ]; then
    SUBNET="192.168.1.0/24"  # Fallback
    echo -e "\033[0;33m[⚠] Auto-detection failed, using default subnet: $SUBNET\033[0m"
fi

C2_TARGET="${C2_TARGET:-https://greeneris.com}"
BEACON_TARGET="${BEACON_TARGET:-http://example.com}"
BEACON_INTERVAL="${BEACON_INTERVAL:-10}"
BEACON_DURATION="${BEACON_DURATION:-30}"
CPU_EXHAUST_DURATION="${CPU_EXHAUST_DURATION:-90}"
IDLE_DURATION="${IDLE_DURATION:-90}"

# Trap to ensure cleanup on exit
trap cleanup EXIT INT TERM

cleanup() {
    echo -e "\n\033[1;33m[🧹] Cleaning up background processes...\033[0m"
    [ ! -z "$BEACON_PID" ] && kill $BEACON_PID 2>/dev/null
    killall yes 2>/dev/null
    jobs -p | xargs -r kill 2>/dev/null
}

# Check if running with appropriate privileges
if [ "$EUID" -ne 0 ] && ! sudo -n true 2>/dev/null; then
    echo -e "\033[0;31m[✘] Some steps require sudo privileges. Please run with sudo or configure passwordless sudo.\033[0m"
    exit 1
fi

# ===============================
# HELPER FUNCTIONS
# ===============================

step () {
  echo -e "\n\033[1;34m[▶] $1\033[0m"
  sleep 2
}

expect () {
  echo -e "\033[0;33m[👁 XDR EXPECTATION]\033[0m $1"
  sleep 3
}

loading () {
  for i in {1..20}; do
    echo -ne "\r⏳ Loading: $i/20"
    sleep 0.3
  done
  echo
}

# ===============================
# ATTACK SIMULATION
# ===============================

step "External connectivity test (curl)"
expect "Network connection event, possible C2 / external communication."
curl -s "$C2_TARGET" > /dev/null || echo "[!] Connection failed (expected in isolated environments)"
sleep 3

# ===============================
step "Attempt to read /etc/shadow (credential access)"
expect "Credential access attempt, high severity alert."
sudo cat /etc/shadow 2>/dev/null || echo "[!] Access denied (expected)"
sleep 3

# ===============================
step "System fingerprinting"
expect "Discovery activity – uname, id, whoami."
uname -a
id
whoami
sleep 3

# ===============================
step "User enumeration"
expect "Account discovery via /etc/passwd access."
cat /etc/passwd
sleep 3

# ===============================
step "Network reconnaissance (Nmap scan on $SUBNET)"
expect "Network scanning behavior detected across local subnet: $SUBNET"
if command -v nmap &> /dev/null; then
    sudo nmap -sn "$SUBNET" 2>/dev/null || echo "[!] Nmap scan failed"
else
    echo "[!] Nmap not installed, skipping network scan"
fi
sleep 3

# ===============================
step "Beaconing simulation (C2-like traffic)"
expect "Repeated outbound connections – beaconing pattern."
(
  for i in {1..3}; do
    curl -s "$BEACON_TARGET" > /dev/null 2>&1
    sleep "$BEACON_INTERVAL"
  done
) &
BEACON_PID=$!
sleep "$BEACON_DURATION"
kill $BEACON_PID 2>/dev/null
wait $BEACON_PID 2>/dev/null
unset BEACON_PID
sleep 2

# ===============================
step "Simulated idle time"
expect "Time gap – analyst sees delayed activity."
loading
sleep "$IDLE_DURATION"

# ===============================
step "Disabling audit logs"
expect "Defense evasion – audit service stopped."
if systemctl is-active --quiet auditd; then
    sudo systemctl stop auditd 2>/dev/null
    sleep 5
    sudo systemctl start auditd 2>/dev/null
    sleep 3
else
    echo "[!] Auditd not running, skipping"
fi

# ===============================
step "Clearing command history"
expect "Anti-forensics behavior detected."
history -c
sleep 3

# ===============================
step "CPU exhaustion attack simulation"
expect "Resource abuse / DoS-like behavior."
yes > /dev/null &
YES_PID=$!

sleep "$CPU_EXHAUST_DURATION"

step "Stopping malicious process"
kill $YES_PID 2>/dev/null
killall yes 2>/dev/null
sleep 2

echo -e "\n\033[1;32m[✔] XDR CREEPER – DEMO COMPLETED\033[0m"
echo -e "\033[1;36mCheck Microsoft Defender XDR portal for correlated incidents.\033[0m"
echo -e "\033[0;90m"
echo "Summary:"
echo "  • Target subnet: $SUBNET"
echo "  • C2 endpoint: $C2_TARGET"
echo "  • Beacon target: $BEACON_TARGET"
echo -e "\033[0m"
