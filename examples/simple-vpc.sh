#!/bin/bash
# Example: Create a simple VPC with one subnet

# Create VPC
sudo ../vpcctl create-vpc --name example-vpc --cidr 10.0.0.0/16

# Create public subnet
sudo ../vpcctl create-subnet --vpc example-vpc --name public --cidr 10.0.1.0/24

# List everything
sudo ../vpcctl list-vpcs

# Deploy a test web server
echo "Starting web server in subnet..."
sudo ip netns exec ns-example-vpc-public python3 -m http.server 8080 &

# Test connectivity
sleep 2
curl http://10.0.1.1:8080

echo "Example complete. Clean up with: sudo ../vpcctl delete-vpc --name example-vpc"
