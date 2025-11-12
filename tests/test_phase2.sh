#!/bin/bash
# Phase 2: Multi-Subnet Communication Test

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
VPCCTL="$SCRIPT_DIR/../vpcctl"

echo "=================================="
echo "Phase 2: Multi-Subnet Testing"
echo "=================================="

# Cleanup first
echo -e "\n[1] Cleaning up any existing test VPC..."
sudo $VPCCTL delete-vpc --name phase2-test 2>/dev/null || true

# Create VPC
echo -e "\n[2] Creating VPC..."
sudo $VPCCTL create-vpc --name phase2-test --cidr 10.20.0.0/16

# Create multiple subnets
echo -e "\n[3] Creating subnets..."
sudo $VPCCTL create-subnet --vpc phase2-test --name web --cidr 10.20.1.0/24
sudo $VPCCTL create-subnet --vpc phase2-test --name app --cidr 10.20.2.0/24
sudo $VPCCTL create-subnet --vpc phase2-test --name db --cidr 10.20.3.0/24

# List subnets
echo -e "\n[4] Listing subnets..."
sudo $VPCCTL list-subnets --vpc phase2-test

# Test 1: Bridge connectivity
echo -e "\n[5] Testing connectivity to bridge (gateway)..."
sudo $VPCCTL test --vpc phase2-test --subnet web --target 10.20.0.1

# Test 2: Inter-subnet connectivity (web -> app)
echo -e "\n[6] Testing web -> app connectivity..."
sudo $VPCCTL test --vpc phase2-test --subnet web --target 10.20.2.2

# Test 3: Inter-subnet connectivity (web -> db)
echo -e "\n[7] Testing web -> db connectivity..."
sudo $VPCCTL test --vpc phase2-test --subnet web --target 10.20.3.2

# Test 4: Deploy web servers
echo -e "\n[8] Deploying web servers in each subnet..."
sudo ip netns exec ns-phase2-test-web python3 -m http.server 8080 > /dev/null 2>&1 &
WEB_PID=$!
sudo ip netns exec ns-phase2-test-app python3 -m http.server 8081 > /dev/null 2>&1 &
APP_PID=$!
sudo ip netns exec ns-phase2-test-db python3 -m http.server 8082 > /dev/null 2>&1 &
DB_PID=$!

sleep 2

# Test 5: HTTP connectivity from host
echo -e "\n[9] Testing HTTP access from host..."
echo "  - Web tier: $(curl -s http://10.20.1.2:8080 | head -n 1)"
echo "  - App tier: $(curl -s http://10.20.2.2:8081 | head -n 1)"
echo "  - DB tier:  $(curl -s http://10.20.3.2:8082 | head -n 1)"

# Test 6: HTTP connectivity between subnets
echo -e "\n[10] Testing HTTP access between subnets..."
sudo $VPCCTL exec --vpc phase2-test --subnet web --command "curl -s http://10.20.2.2:8081" > /dev/null
echo "  ✓ Web can reach App"
sudo $VPCCTL exec --vpc phase2-test --subnet app --command "curl -s http://10.20.3.2:8082" > /dev/null
echo "  ✓ App can reach DB"

# Describe a subnet
echo -e "\n[11] Describing 'web' subnet..."
sudo $VPCCTL describe-subnet --vpc phase2-test --subnet web

# Cleanup
echo -e "\n[12] Cleaning up..."
kill $WEB_PID $APP_PID $DB_PID 2>/dev/null || true
sudo $VPCCTL delete-vpc --name phase2-test

echo -e "\n=================================="
echo "✓ Phase 2 tests completed!"
echo "=================================="