# Proxmox VE Cloud-Init Automation Scripts

Automated VM creation in Proxmox VE using cloud-init with Ubuntu Server, automatic updates, and Tailscale integration.

## Features

- **Rapid Deployment**: VMs ready in 2-3 minutes vs 15-20 minutes manual setup
- **Consistent Configuration**: Same setup every time
- **Automatic Updates**: System updates and upgrades during first boot
- **Tailscale Integration**: Automatic VPN connection with auth key
- **Flexible Networking**: DHCP or static IP configuration
- **Security**: Password hashing and sudo configuration

## Prerequisites

1. Proxmox VE 7.0+ with cloud-init package installed
2. Internet connection for downloading Ubuntu cloud image
3. Tailscale account with auth keys
4. Sufficient storage space (recommended: 10GB+ per VM)
5. Network bridge configured (default: vmbr0)

## Initial Setup

### 1. Install Required Packages on Proxmox

```bash
# Update Proxmox system
apt update && apt upgrade -y

# Install cloud-init support
apt install cloud-init -y

# Install Python3 for password hashing
apt install python3 -y
```

### 2. Download and Setup Ubuntu Cloud Template

```bash
# Navigate to Proxmox templates directory
cd /var/lib/vz/template/iso

# Download Ubuntu Server cloud image (22.04 LTS)
wget https://cloud-images.ubuntu.com/jammy/current/jammy-server-cloudimg-amd64.img

# Create VM template (using ID 9000)
qm create 9000 --name ubuntu-cloud-template --memory 2048 --cores 2 --net0 virtio,bridge=vmbr0

# Import the cloud image as disk
qm importdisk 9000 jammy-server-cloudimg-amd64.img local-lvm

# Configure the VM to use the imported disk
qm set 9000 --scsihw virtio-scsi-pci --scsi0 local-lvm:vm-9000-disk-0

# Set boot configuration
qm set 9000 --boot c --bootdisk scsi0

# Add cloud-init drive
qm set 9000 --ide2 local-lvm:cloudinit

# Configure serial console (optional but recommended)
qm set 9000 --serial0 socket --vga serial0

# Convert VM to template
qm template 9000
```

### 3. Setup Cloud-Init Configuration

```bash
# Create snippets directory if it doesn't exist
mkdir -p /var/lib/vz/snippets

# Copy the user-data template to snippets directory
cp user-data-template.yml /var/lib/vz/snippets/

# Make the creation script executable
chmod +x create-vm.sh
```

### 4. Get Tailscale Auth Key

1. Go to [Tailscale Admin Console](https://login.tailscale.com/admin/settings/keys)
2. Generate a new auth key
3. Configure key settings:
   - **Reusable**: Yes (for multiple VMs)
   - **Ephemeral**: No (unless you want temporary nodes)
   - **Pre-authorized**: Yes (skip manual approval)
4. Copy the generated key (starts with `tskey-auth-`)

## Usage

### Basic VM Creation (DHCP)

```bash
./create-vm.sh <vm-id> <username> <password> <hostname> <tailscale-key>
```

Example:
```bash
./create-vm.sh 101 myuser mypassword webserver-01 tskey-auth-xxxxx-xxxxx-xxxxx
```

### VM Creation with Static IP

```bash
./create-vm.sh <vm-id> <username> <password> <hostname> <tailscale-key> "<ip/cidr>,<gateway>"
```

Example:
```bash
./create-vm.sh 102 admin secretpass db-server-01 tskey-auth-xxxxx-xxxxx-xxxxx "192.168.1.100/24,192.168.1.1"
```

### Advanced Usage with Custom Template

```bash
./create-vm.sh <vm-id> <username> <password> <hostname> <tailscale-key> [static-ip] [template-id] [storage]
```

Example:
```bash
./create-vm.sh 103 myuser mypass webserver-02 tskey-auth-xxxxx-xxxxx-xxxxx "" 9001 local-zfs
```

## Parameters

| Parameter | Required | Default | Description |
|-----------|----------|---------|-------------|
| `vm-id` | Yes | - | Unique VM identifier in Proxmox |
| `username` | Yes | - | User account name |
| `password` | Yes | - | User password (will be hashed) |
| `hostname` | Yes | - | Machine hostname |
| `tailscale-key` | Yes | - | Tailscale authentication key |
| `static-ip` | No | DHCP | Static IP in format "IP/CIDR,GATEWAY" |
| `template-id` | No | 9000 | Template VM ID to clone from |
| `storage` | No | local-lvm | Storage pool name |

## Monitoring VM Creation

```bash
# Watch VM status
watch qm status <vm-id>

# Check cloud-init progress
qm monitor <vm-id>
# Then type: info status

# Access VM console
qm terminal <vm-id>

# Check cloud-init logs (after VM boots)
qm guest exec <vm-id> -- tail -f /var/log/cloud-init-output.log
```

## Troubleshooting

### Common Issues

1. **VM ID already exists**
   ```bash
   # Check existing VMs
   qm list
   # Use a different VM ID
   ```

2. **Template not found**
   ```bash
   # List available templates
   qm list | grep template
   # Verify template ID in script parameters
   ```

3. **Storage not found**
   ```bash
   # List available storage
   pvesm status
   # Use correct storage name in script
   ```

4. **Cloud-init not working**
   ```bash
   # Check if cloud-init is installed on template
   qm start 9000
   qm terminal 9000
   # Inside VM: dpkg -l | grep cloud-init
   ```

5. **Tailscale not connecting**
   - Verify auth key is valid and not expired
   - Check if key has correct permissions (pre-authorized, reusable)
   - Check VM internet connectivity

### Log Locations

- **Cloud-init logs**: `/var/log/cloud-init*.log`
- **Tailscale logs**: `journalctl -u tailscaled`
- **System logs**: `/var/log/syslog`

## Customization

### Modify User-Data Template

Edit `/var/lib/vz/snippets/user-data-template.yml` to:
- Add additional packages
- Include SSH keys
- Configure additional services
- Set timezone and locale

### Example SSH Key Addition

```yaml
ssh_authorized_keys:
  - ssh-rsa AAAAB3NzaC1yc2EAAAA... user@workstation
```

### Example Additional Packages

```yaml
packages:
  - curl
  - wget
  - git
  - htop
  - unattended-upgrades
  - docker.io
  - nginx
```

## Security Considerations

- Passwords are automatically hashed using SHA-512
- Tailscale provides encrypted network access
- Unattended upgrades enabled for security patches
- Sudo access configured for created user
- Consider using SSH keys instead of passwords for production

## File Structure

```
.
├── README.md                    # This file
├── create-vm.sh                 # VM creation script
├── user-data-template.yml       # Cloud-init user-data template
└── examples/
    ├── static-ip-example.sh     # Example with static IP
    └── dhcp-example.sh          # Example with DHCP
```

## Support

For issues and questions:
- Check Proxmox VE documentation
- Review cloud-init documentation
- Verify Tailscale configuration
- Check VM console for boot errors

## License

This project is provided as-is for educational and operational use.