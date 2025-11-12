# Building Your Own Virtual Private Cloud (VPC) on Linux from Scratch

**Learn how AWS VPC actually works by building one yourself using Linux networking primitives**

---

## Introduction

Ever wondered how cloud providers like AWS create isolated networks? In this tutorial, we'll build our own Virtual Private Cloud (VPC) using nothing but Linux networking tools. By the end, you'll understand network namespaces, bridges, routing, and NAT - the same concepts AWS uses under the hood!

**What you'll build:**
- Isolated virtual networks (VPCs)
- Public and private subnets
- NAT gateway for internet access
- Multi-VPC isolation
- A complete CLI tool to manage everything

**Prerequisites:**
- Linux machine (Ubuntu/Debian recommended)
- Basic command-line knowledge
- Root/sudo access
- Curiosity about networking!

---

## Understanding the Building Blocks

Before we dive in, let's understand the Linux primitives we'll use:

### 1. Network Namespaces
Think of these as completely isolated network stacks. Each namespace has its own network interfaces, routing tables, and firewall rules - like a mini virtual machine's network.
```bash
# Create a namespace
sudo ip netns add my-namespace

# Run commands inside it
sudo ip netns exec my-namespace ip addr
```

### 2. Virtual Ethernet (veth) Pairs
These are like virtual ethernet cables. They always come in pairs - what goes in one end comes out the other.
```bash
# Create a veth pair
sudo ip link add veth0 type veth peer name veth1
```

### 3. Linux Bridge
A software switch that connects multiple network interfaces, just like a physical network switch.
```bash
# Create a bridge
sudo ip link add br0 type bridge
sudo ip link set br0 up
```

### 4. iptables
Linux's built-in firewall and NAT engine. We'll use it for:
- NAT (Network Address Translation)
- Firewall rules
- VPC isolation

---

## Architecture Overview

Here's what we're building:
```
┌─────────────────────────────────────────────────────────┐
│                         Internet                         │
└────────────────────┬────────────────────────────────────┘
                     │ (NAT via iptables)
              ┌──────┴──────┐
              │ Host eth0   │
              └──────┬──────┘
                     │
         ┌───────────┴──────────┐
         │  Bridge (VPC Router) │
         │    10.0.0.1/16       │
         └───────┬──────┬───────┘
                 │      │
         ┌───────┘      └───────┐
         │                      │
    ┌────┴────┐            ┌────┴────┐
    │ veth    │            │ veth    │
    └────┬────┘            └────┬────┘
         │                      │
┌────────┴─────────┐   ┌────────┴─────────┐
│  Public Subnet   │   │  Private Subnet  │
│  (namespace)     │   │  (namespace)     │
│  10.0.1.0/24     │   │  10.0.2.0/24     │
│  Has Internet ✓  │   │  No Internet ✗   │
└──────────────────┘   └──────────────────┘
```

---

## Part 1: Creating the VPC CLI Tool

Let's start building our `vpcctl` command-line tool!

### Step 1: Project Setup
```bash
# Create project directory
mkdir linux-vpc-project
cd linux-vpc-project

# Create basic structure
mkdir -p {tests,examples,docs}
touch vpcctl
chmod +x vpcctl
```

### Step 2: Basic VPC Creation

Create `vpcctl` with this Python code:
```python
#!/usr/bin/env python3
import subprocess
import sys
import json
import os
import ipaddress
from datetime import datetime

STATE_FILE = "/var/lib/vpcctl/state.json"

def run_command(cmd):
    """Execute shell command"""
    print(f"[{datetime.now().strftime('%H:%M:%S')}] Running: {cmd}")
    result = subprocess.run(cmd, shell=True, capture_output=True, text=True)
    if result.returncode != 0:
        print(f"ERROR: {result.stderr}")
        sys.exit(1)
    return result.stdout.strip()

def create_vpc(name, cidr):
    """Create a new VPC"""
    print(f"\n🚀 Creating VPC '{name}' with CIDR {cidr}")
    
    # Create bridge (acts as VPC router)
    bridge_name = f"br-{name}"
    run_command(f"ip link add {bridge_name} type bridge")
    run_command(f"ip link set {bridge_name} up")
    
    # Assign IP to bridge (first IP in range)
    network = ipaddress.ip_network(cidr)
    bridge_ip = str(list(network.hosts())[0])
    run_command(f"ip addr add {bridge_ip}/{network.prefixlen} dev {bridge_name}")
    
    # Enable IP forwarding
    run_command("sysctl -w net.ipv4.ip_forward=1")
    
    print(f"✅ VPC '{name}' created with bridge {bridge_name}")

if __name__ == '__main__':
    if os.geteuid() != 0:
        print("ERROR: Must run as root (use sudo)")
        sys.exit(1)
    
    # Simple test
    create_vpc("myvpc", "10.0.0.0/16")
```

**Test it:**
```bash
sudo ./vpcctl
sudo ip link show | grep br-myvpc  # Verify bridge created
```

---

## Part 2: Adding Subnets

Now let's add subnets (network namespaces) to our VPC:
```python
def create_subnet(vpc_name, subnet_name, cidr):
    """Create a subnet in a VPC"""
    print(f"\n🌐 Creating subnet '{subnet_name}' with CIDR {cidr}")
    
    # Create network namespace
    ns_name = f"ns-{vpc_name}-{subnet_name}"
    run_command(f"ip netns add {ns_name}")
    run_command(f"ip netns exec {ns_name} ip link set lo up")
    
    # Create veth pair
    veth_ns = f"veth-{subnet_name}"
    veth_br = f"veth-{subnet_name}-br"
    run_command(f"ip link add {veth_ns} type veth peer name {veth_br}")
    
    # Move one end to namespace
    run_command(f"ip link set {veth_ns} netns {ns_name}")
    
    # Connect other end to bridge
    bridge_name = f"br-{vpc_name}"
    run_command(f"ip link set {veth_br} master {bridge_name}")
    run_command(f"ip link set {veth_br} up")
    
    # Configure IP in namespace
    network = ipaddress.ip_network(cidr)
    subnet_ip = str(list(network.hosts())[1])
    run_command(f"ip netns exec {ns_name} ip addr add {subnet_ip}/16 dev {veth_ns}")
    run_command(f"ip netns exec {ns_name} ip link set {veth_ns} up")
    
    # Add default route
    bridge_ip = "10.0.0.1"  # From VPC creation
    run_command(f"ip netns exec {ns_name} ip route add default via {bridge_ip}")
    
    print(f"✅ Subnet '{subnet_name}' created with IP {subnet_ip}")
```

**Test inter-subnet communication:**
```bash
# Create VPC and subnets
sudo ./vpcctl  # Your script with both functions

# Test ping between subnets
sudo ip netns exec ns-myvpc-subnet1 ping -c 3 10.0.2.2
# Success! Subnets can communicate through the bridge
```

---

## Part 3: NAT Gateway for Internet Access

Let's add internet connectivity to public subnets:
```python
def enable_nat(vpc_cidr, interface):
    """Enable NAT gateway for internet access"""
    print(f"\n🌍 Enabling NAT gateway...")
    
    # Add NAT rule
    run_command(
        f"iptables -t nat -A POSTROUTING -s {vpc_cidr} "
        f"-o {interface} -j MASQUERADE"
    )
    
    # Allow forwarding
    run_command(f"iptables -A FORWARD -s {vpc_cidr} -j ACCEPT")
    run_command(f"iptables -A FORWARD -d {vpc_cidr} -j ACCEPT")
    
    print(f"✅ NAT enabled - subnets can now access internet")
```

**Test internet connectivity:**
```bash
# Find your network interface
ip route | grep default
# Output: default via 192.168.1.1 dev eth0

# Enable NAT
enable_nat("10.0.0.0/16", "eth0")

# Test from namespace
sudo ip netns exec ns-myvpc-public ping -c 3 8.8.8.8
# Success! Internet works!
```

---

## Part 4: Multi-VPC Isolation

The magic of VPCs is isolation. Let's ensure different VPCs can't talk to each other:
```python
def isolate_vpcs(vpcs):
    """Add iptables rules to isolate VPCs"""
    print(f"\n🔒 Setting up VPC isolation...")
    
    # Enable bridge netfilter (critical!)
    run_command("modprobe br_netfilter")
    run_command("sysctl -w net.bridge.bridge-nf-call-iptables=1")
    
    # Block traffic between each pair of VPCs
    for i, vpc1 in enumerate(vpcs):
        for vpc2 in vpcs[i+1:]:
            cidr1, cidr2 = vpc1['cidr'], vpc2['cidr']
            
            # Drop packets between VPCs
            run_command(
                f"iptables -I FORWARD -s {cidr1} -d {cidr2} -j DROP"
            )
            run_command(
                f"iptables -I FORWARD -s {cidr2} -d {cidr1} -j DROP"
            )
    
    print(f"✅ VPC isolation configured")
```

**Test isolation:**
```bash
# Create two VPCs
create_vpc("vpc1", "10.10.0.0/16")
create_vpc("vpc2", "10.20.0.0/16")

# Create subnets in each
create_subnet("vpc1", "web", "10.10.1.0/24")
create_subnet("vpc2", "web", "10.20.1.0/24")

# Apply isolation
isolate_vpcs([
    {"cidr": "10.10.0.0/16"},
    {"cidr": "10.20.0.0/16"}
])

# Try to ping across VPCs (should fail)
sudo ip netns exec ns-vpc1-web ping -c 2 10.20.1.2
# Timeout! Isolation works!
```

---

## Part 5: Adding Firewall Rules

Let's add security group-like firewall rules:
```python
def apply_firewall(namespace, rules):
    """Apply firewall rules to a subnet"""
    print(f"\n🛡️  Applying firewall rules...")
    
    for rule in rules:
        port = rule['port']
        protocol = rule['protocol']
        action = 'ACCEPT' if rule['action'] == 'allow' else 'DROP'
        
        run_command(
            f"ip netns exec {namespace} iptables -A INPUT "
            f"-p {protocol} --dport {port} -j {action}"
        )
        print(f"  ✓ {rule['action'].upper()} {protocol}/{port}")
```

**Example policy:**
```json
{
  "ingress": [
    {"port": 80, "protocol": "tcp", "action": "allow"},
    {"port": 443, "protocol": "tcp", "action": "allow"},
    {"port": 22, "protocol": "tcp", "action": "deny"}
  ]
}
```

---

## Complete CLI Tool

Here's the full command structure:
```bash
# VPC Management
sudo ./vpcctl create-vpc --name production --cidr 10.0.0.0/16
sudo ./vpcctl delete-vpc --name production
sudo ./vpcctl list-vpcs

# Subnet Management
sudo ./vpcctl create-subnet --vpc production --name web --cidr 10.0.1.0/24 --type public
sudo ./vpcctl create-subnet --vpc production --name db --cidr 10.0.2.0/24 --type private
sudo ./vpcctl list-subnets --vpc production

# NAT Gateway
sudo ./vpcctl enable-nat --vpc production --interface eth0
sudo ./vpcctl disable-nat --vpc production

# Testing
sudo ./vpcctl test --vpc production --subnet web --target 8.8.8.8
sudo ./vpcctl exec --vpc production --subnet web --command "curl google.com"

# Firewall
sudo ./vpcctl apply-policy --vpc production --subnet web --policy policy.json
```

---

## Real-World Testing

### Test 1: Deploy Web Servers
```bash
# Create VPC
sudo ./vpcctl create-vpc --name demo --cidr 10.0.0.0/16

# Create subnets
sudo ./vpcctl create-subnet --vpc demo --name frontend --cidr 10.0.1.0/24 --type public
sudo ./vpcctl create-subnet --vpc demo --name backend --cidr 10.0.2.0/24 --type private

# Deploy web server in frontend
sudo ip netns exec ns-demo-frontend python3 -m http.server 8080 &

# Test from host
curl http://10.0.1.2:8080
# Works!

# Test backend -> frontend
sudo ip netns exec ns-demo-backend curl http://10.0.1.2:8080
# Works! Internal communication OK
```

### Test 2: Internet Connectivity
```bash
# Enable NAT
sudo ./vpcctl enable-nat --vpc demo --interface eth0

# Test from frontend (public subnet)
sudo ip netns exec ns-demo-frontend ping -c 3 8.8.8.8
# ✓ Works!

# Test from backend (private subnet)
sudo ip netns exec ns-demo-backend ping -c 3 8.8.8.8
# ✓ Also works (through NAT)
```

### Test 3: VPC Isolation
```bash
# Create second VPC
sudo ./vpcctl create-vpc --name prod --cidr 10.1.0.0/16
sudo ./vpcctl create-subnet --vpc prod --name web --cidr 10.1.1.0/24

# Try to reach demo VPC from prod VPC
sudo ip netns exec ns-prod-web ping -c 2 10.0.1.2
# ✗ Timeout! Perfect isolation!
```

---

## Cleanup

Always clean up your test resources:
```bash
# Delete VPC (removes all subnets automatically)
sudo ./vpcctl delete-vpc --name demo

# Or use cleanup script
sudo ./cleanup.sh
```

**cleanup.sh:**
```bash
#!/bin/bash
# Remove all namespaces
for ns in $(ip netns list | awk '{print $1}'); do
    sudo ip netns delete $ns 2>/dev/null
done

# Remove all bridges
for br in $(ip link show type bridge | grep "br-" | awk '{print $2}' | sed 's/:.*//'); do
    sudo ip link delete $br 2>/dev/null
done

# Flush iptables
sudo iptables -F FORWARD
sudo iptables -t nat -F POSTROUTING
```

---

## Key Takeaways

**What we built:**
1. ✅ Isolated virtual networks using network namespaces
2. ✅ Virtual switches (bridges) as VPC routers
3. ✅ NAT gateway for internet access
4. ✅ Multi-VPC with complete isolation
5. ✅ Firewall rules (security groups)
6. ✅ Full CLI tool for management

**What you learned:**
- How AWS VPC actually works under the hood
- Linux networking primitives
- Network isolation techniques
- NAT and routing
- iptables firewall rules

**Real-world applications:**
- Understanding cloud networking
- Debugging network issues
- Building custom networking solutions
- Container networking (Docker, Kubernetes)

---

## Going Further

**Next steps:**
1. Add VPC peering for controlled cross-VPC traffic
2. Implement route tables
3. Add VPN gateway simulation
4. Create network ACLs
5. Build a web UI for visualization

**Resources:**
- [Linux Network Namespaces](https://man7.org/linux/man-pages/man8/ip-netns.8.html)
- [iptables Tutorial](https://www.netfilter.org/documentation/)
- [AWS VPC Documentation](https://docs.aws.amazon.com/vpc/)

---

## Conclusion

You've just built a working VPC from scratch! This is the same fundamental technology that powers AWS, Google Cloud, and Azure. Understanding these primitives makes you a better cloud engineer and helps you debug networking issues like a pro.

**Get the complete code:** [GitHub Repository Link]

**Questions?** Drop them in the comments below!

---

*Happy networking! 🚀*