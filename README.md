# Linux VPC - Virtual Private Cloud Implementation

A complete VPC implementation using Linux networking primitives (network namespaces, veth pairs, bridges, iptables).

## Features

- ✅ Create isolated Virtual Private Clouds (VPCs)
- ✅ Multi-subnet support with public/private types
- ✅ NAT gateway for internet access
- ✅ Multi-VPC isolation
- ✅ Inter-subnet routing
- ✅ Basic firewall rules (Security Groups)
- ✅ Full lifecycle management

## Architecture
```
[Internet] <--NAT--> [Host Interface]
                          |
                     [Bridge (VPC Router)]
                          |
          +---------------+---------------+
          |                               |
    [veth pair]                     [veth pair]
          |                               |
   [Public Subnet]                 [Private Subnet]
   (namespace)                     (namespace)
   - Has internet                  - No internet
   - 10.0.1.0/24                  - 10.0.2.0/24
```

## Requirements

- Linux kernel 3.8+ (network namespaces support)
- Root/sudo access
- `iproute2` package
- `iptables`
- Python 3.6+

## Installation
```bash
git clone <your-repo>
cd linux-vpc-project
chmod +x vpcctl
```

## Quick Start
```bash
# Create a VPC
sudo ./vpcctl create-vpc --name production --cidr 10.0.0.0/16

# Create subnets
sudo ./vpcctl create-subnet --vpc production --name web --cidr 10.0.1.0/24 --type public
sudo ./vpcctl create-subnet --vpc production --name db --cidr 10.0.2.0/24 --type private

# Enable internet access
sudo ./vpcctl enable-nat --vpc production --interface <your-interface>

# Test connectivity
sudo ./vpcctl test --vpc production --subnet web --target 8.8.8.8

# Deploy a web server
sudo ip netns exec ns-production-web python3 -m http.server 8080 &
curl http://10.0.1.2:8080

# Cleanup
sudo ./vpcctl delete-vpc --name production
```

## Commands

| Command | Description |
|---------|-------------|
| `create-vpc` | Create a new VPC |
| `delete-vpc` | Delete a VPC |
| `list-vpcs` | List all VPCs |
| `show` | Show VPC details |
| `create-subnet` | Create subnet in VPC |
| `delete-subnet` | Delete a subnet |
| `list-subnets` | List subnets in VPC |
| `describe-subnet` | Show subnet details |
| `enable-nat` | Enable internet access |
| `disable-nat` | Disable NAT |
| `test` | Test connectivity |
| `exec` | Run command in subnet |
| `apply-policy` | Apply firewall rules |

## Examples

See `examples/` directory for complete scenarios.

## Testing
```bash
# Run test suites
./tests/test_phase2.sh  # Multi-subnet routing
./tests/test_phase3.sh  # NAT gateway
./tests/test_phase4.sh  # VPC isolation
```

## Project Structure
```
linux-vpc-project/
├── vpcctl              # Main CLI tool
├── README.md
├── cleanup.sh          # Cleanup script
├── Makefile
├── tests/              # Test scripts
├── examples/           # Example configurations
└── docs/               # Documentation
```

## How It Works

1. **Network Namespaces**: Each subnet runs in isolated namespace
2. **veth Pairs**: Virtual ethernet cables connect namespaces to bridge
3. **Linux Bridge**: Acts as VPC router, forwards packets between subnets
4. **iptables**: Provides NAT gateway and firewall rules
5. **Routing**: Automatic route configuration for internet and inter-subnet traffic

## License

MIT
# vpc-network
