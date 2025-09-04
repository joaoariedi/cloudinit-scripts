#!/bin/bash

# Parameters
VM_ID=$1
USERNAME=$2
PASSWORD=$3
HOSTNAME=$4
TAILSCALE_KEY=$5
STATIC_IP=$6  # Optional: format "192.168.1.100/24,192.168.1.1" (IP/CIDR,GATEWAY)
TEMPLATE_ID=${7:-9000}
STORAGE=${8:-local-lvm}

# Validate required parameters
if [ $# -lt 5 ]; then
    echo "Usage: $0 <vm-id> <username> <password> <hostname> <tailscale-key> [static-ip] [template-id] [storage]"
    echo ""
    echo "Examples:"
    echo "  DHCP: $0 101 myuser mypass webserver-01 tskey-xxxxx"
    echo "  Static IP: $0 101 myuser mypass webserver-01 tskey-xxxxx 192.168.1.100/24,192.168.1.1"
    exit 1
fi

# Check if VM ID already exists
if qm status $VM_ID &>/dev/null; then
    echo "Error: VM ID $VM_ID already exists"
    exit 1
fi

# Generate password hash
PASSWORD_HASH=$(python3 -c "import crypt; print(crypt.crypt('$PASSWORD', crypt.mksalt(crypt.METHOD_SHA512)))")

# Generate user-data from template
sed -e "s/\${USERNAME}/$USERNAME/g" \
    -e "s/\${PASSWORD_HASH}/$PASSWORD_HASH/g" \
    -e "s/\${HOSTNAME}/$HOSTNAME/g" \
    -e "s/\${TAILSCALE_AUTH_KEY}/$TAILSCALE_KEY/g" \
    /var/lib/vz/snippets/user-data-template.yml > /var/lib/vz/snippets/user-data-$VM_ID.yml

echo "Creating VM $VM_ID from template $TEMPLATE_ID..."

# Clone from template
qm clone $TEMPLATE_ID $VM_ID --name $HOSTNAME

# Configure cloud-init user-data
qm set $VM_ID --cicustom "user=local:snippets/user-data-$VM_ID.yml"

# Configure network - DHCP or Static IP
if [ -n "$STATIC_IP" ]; then
    echo "Configuring static IP: $STATIC_IP"
    qm set $VM_ID --ipconfig0 ip=$STATIC_IP
else
    echo "Configuring DHCP"
    qm set $VM_ID --ipconfig0 ip=dhcp
fi

# Start VM
echo "Starting VM $VM_ID ($HOSTNAME)..."
qm start $VM_ID

echo ""
echo "VM $VM_ID created successfully!"
echo "Hostname: $HOSTNAME"
echo "Network: $([ -n "$STATIC_IP" ] && echo "Static IP: $STATIC_IP" || echo "DHCP")"
echo "Tailscale will connect automatically during boot."
echo ""
echo "Monitor progress: qm monitor $VM_ID"
echo "Console access: qm terminal $VM_ID"