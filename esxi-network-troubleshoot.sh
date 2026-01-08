###########################################################
# GUIA DE TROUBLESHOOTING E CONFIGURAÇÃO DE REDE NO ESXi #
###########################################################

# Autor: Paulo Henrique da Silva Motta Rodrigues
# Testado em: VMware ESXi 8.0
# Data do teste: 08/01/2026
# Uso: este arquivo é um catálogo; copie e rode os comandos conforme necessidade.

### 1. Diagnóstico geral de rede ###
esxcli network ip interface list                     # Lista VMkernel NICs (IPs, MTU, serviços)
esxcli network nic list                              # Lista uplinks físicos e status (up/down)
esxcli network nic stats get -n vmnicX               # Estatísticas detalhadas da NIC vmnicX
esxcli network nic get -n vmnicX                     # Detalhes de link (speed/duplex/driver)
esxcli network ip neighbor list                      # Tabela ARP
esxcli network ip route ipv4 list                    # Rotas IPv4 ativas
esxcli network ip netstack list                      # Pilhas TCP/IP disponíveis

### 2. Manipulação de interfaces físicas ###
esxcli network nic down -n vmnicX                    # Derruba a NIC física vmnicX
esxcli network nic up -n vmnicX                      # Levanta a NIC física vmnicX

### 3. Port Groups e vSwitch ###
esxcli network vswitch standard list                 # Lista vSwitches padrão e uplinks
esxcli network vswitch standard portgroup list       # Lista Port Groups padrão e VLANs
esxcli network vswitch standard portgroup add --portgroup-name=PGTEST --vswitch-name=vSwitch1   # Cria PGTEST
esxcli network vswitch standard portgroup set --portgroup-name=PGTEST --vlan-id=100             # Ajusta VLAN
esxcli network vswitch standard portgroup remove --portgroup-name=PGTEST --vswitch-name=vSwitch1 # Remove PGTEST
esxcli network vswitch standard set --vswitch-name=vSwitch1 --mtu=9000                          # Ajusta MTU (jumbo)

### 4. VMkernel NICs ###
esxcli network ip interface add --interface-name=vmk1 --portgroup-name=PGTEST --ip-address=192.168.100.10 --subnet-mask=255.255.255.0  # Cria vmk1
esxcli network ip interface ipv4 set --interface-name=vmk1 --ipv4=192.168.100.20 --netmask=255.255.255.0 --type=static                # Ajusta IP vmk1
esxcli network ip interface remove --interface-name=vmk1                                                                               # Remove vmk1

### 5. Rotas ###
esxcli network ip route ipv4 add --gateway 192.168.100.1 --network 192.168.200.0 --netmask 255.255.255.0   # Adiciona rota estática
esxcli network ip route ipv4 remove --gateway 192.168.100.1 --network 192.168.200.0 --netmask 255.255.255.0 # Remove rota

### 6. Testes de conectividade ###
esxcli network diag ping -I vmk1 -H 192.168.100.10                   # Ping via VMkernel específico
esxcli network diag ping -I vmk1 -H 192.168.100.10 -s 8972           # Jumbo frames via esxcli
vmkping -I vmk1 192.168.100.10                                       # vmkping (ideal p/ serviços)
vmkping -I vmk1 --netstack=vmotion 192.168.100.10                    # vmkping usando pilha vMotion
vmkping -I vmk1 -s 8972 192.168.100.10                               # vmkping com jumbo frames
nc -zv 192.168.100.50 443                                            # Teste TCP: checa se porta 443 está aberta
nc -zvu 192.168.100.50 123                                           # Teste UDP: checa NTP (porta 123)

### 7. Serviços ###
/etc/init.d/hostd restart                                            # Reinicia hostd (gerenciamento); não reinicia VMs
/etc/init.d/vpxa restart                                             # Reinicia vpxa (agente do vCenter); não reinicia VMs
/bin/services.sh restart                                             # Reinicia todos serviços; pode impactar VMkernel temporariamente

### 8. Monitoramento ###
watch -n 2 "ps -c | grep -E 'hostd|vpxa|sfcbd|watchdog|ntpd'"        # Processos essenciais em loop
watch -n 2 "esxcli network ip interface list"                        # Status das VMkernel NICs em loop
watch -n 2 "esxcli network nic list"                                 # Status dos uplinks em loop
tail -f /var/log/hostd.log                                           # Log de hostd em tempo real
tail -f /var/log/vmkernel.log                                        # Log do kernel em tempo real
tail -f /var/log/vobd.log                                            # Eventos do host em tempo real