# #!/bin/bash
# # Master cleanup script - removes all VPC resources

# echo "=== VPC Cleanup Script ==="

# # Remove all namespaces starting with ns-
# echo "Cleaning up namespaces..."
# for ns in $(ip netns list | awk '{print $1}'); do
#     if [[ $ns == ns-* ]]; then
#         echo "  Deleting namespace: $ns"
#         sudo ip netns delete $ns 2>/dev/null
#     fi
# done

# # Remove all bridges starting with br-
# echo "Cleaning up bridges..."
# for bridge in $(ip link show type bridge | grep "br-" | awk '{print $2}' | sed 's/:.*//'); do
#     echo "  Deleting bridge: $bridge"
#     sudo ip link delete $bridge 2>/dev/null
# done

# # Remove all veth pairs starting with veth-
# echo "Cleaning up veth pairs..."
# for veth in $(ip link show type veth | grep "veth-" | awk '{print $2}' | sed 's/:.*//'); do
#     echo "  Deleting veth: $veth"
#     sudo ip link delete $veth 2>/dev/null
# done

# # Clear iptables rules related to VPC
# echo "Cleaning up iptables rules..."
# sudo iptables -t nat -F 2>/dev/null
# sudo iptables -t filter -F 2>/dev/null

# # Remove state file
# echo "Removing state file..."
# sudo rm -f /var/lib/vpcctl/state.json

# echo "=== Cleanup complete ==="


#!/bin/bash
# Master cleanup script - removes all VPC resources

echo "=== VPC Cleanup Script ==="

# Remove all namespaces starting with ns-
echo "Cleaning up namespaces..."
for ns in $(ip netns list | awk '{print $1}'); do
    if [[ $ns == ns-* ]]; then
        echo "  Deleting namespace: $ns"
        sudo ip netns delete $ns 2>/dev/null
    fi
done

# Remove all bridges starting with br-
echo "Cleaning up bridges..."
for bridge in $(ip link show type bridge | grep "br-" | awk '{print $2}' | sed 's/:.*//'); do
    echo "  Deleting bridge: $bridge"
    sudo ip link delete $bridge 2>/dev/null
done

# Remove all veth pairs starting with v-
echo "Cleaning up veth pairs..."
for veth in $(ip link show type veth | grep "v-" | awk '{print $2}' | sed 's/:.*//'); do
    echo "  Deleting veth: $veth"
    sudo ip link delete $veth 2>/dev/null
done

# Clear iptables rules related to VPC
echo "Cleaning up iptables rules..."
sudo iptables -F FORWARD 2>/dev/null
sudo iptables -t nat -F POSTROUTING 2>/dev/null

# Remove state file
echo "Removing state file..."
sudo rm -f /var/lib/vpcctl/state.json

echo "=== Cleanup complete ==="