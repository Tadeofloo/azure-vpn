# Azure Point-To-Site (P2S) VPN & Private Access Deployment

## Overview

This Terraform project deploys a secure network architecture in Microsoft Azure that allows remote users (specifically Linux users, as shown in the architecture) to securely connect to private resources within a Virtual Network (VNet).

This solution implements a Point-To-Site (P2S) VPN with certificate-based authentication, providing private access to:

- A **Linux Virtual Machine** (in an internal subnet, accessible via SSH).
- An **Azure Storage Account** (Azure Files) with public network access disabled, securely accessible via a Private Endpoint.

## Architecture Diagram

The complete infrastructure design is detailed in the following diagram:

![Azure VPN Architecture](https://skillimages.blob.core.windows.net/skillimages/azure-vpn-diagram.drawio%20%281%29.png)

### Key Architecture Components

| Component | Description |
|---|---|
| **Local user (with Linux)** | Connects over the Internet using a VPN client certificate. |
| **Virtual Network Gateway** | VPN termination point with an Azure Public IP. Authenticates the local user using the root certificate provided in the P2S configuration. |
| **Virtual Network (VNet)** | `10.0.0.0/16` |
| **Gateway Subnet** | `10.0.1.0/24` — Location of the Virtual Network Gateway. |
| **snet-Internal** | Subnet `10.0.2.0/24` |
| **Linux VM** | Private NIC `10.0.2.4` with authorized key. "Secure Access with SSH" from the VPN user. |
| **Storage Account** | "Storage Account with Public network access disabled." Secure access via Private Endpoint ("Secure Access (SMB share Mount)"). |

## Terraform Project Structure

The Terraform files that make up this deployment are organized as follows:

```
terraform/
├── main.tf   # Base configuration, providers (azure), Resource Group creation, and common variables
├── vpn.tf    # Network configuration (VNet, Subnets, Public IPs), the Virtual Network Gateway,
│             # and Point-To-Site VPN configuration (including root certificate data).
│             # Also manages the creation of Private Endpoints for the Storage Account.
└── vms.tf    # Deployment of the Linux Virtual Machine, its Network Interface,
              # and authorized SSH keys configuration.
```

## Prerequisites

Before attempting to deploy this infrastructure, ensure you have the following:

- **Azure Subscription**: Owner or Contributor permissions to create resources (Resource Group, VNet, VNG, VM, Storage Account).
- **Terraform**: Installed locally.
- **Azure CLI**: Installed and authenticated (`az login`).
- **VPN Certificates Generation**: It is crucial to generate the certificates for P2S authentication. You must:
  - Generate a Root Certificate (Root CA).
  - Generate a Client Certificate for the local user, signed by the Root Certificate.
  - > **Note:** The public key information of the Root Certificate must be provided to Terraform for the Gateway configuration. (See [Variables](#2-define-variables) section).
- **Authorized SSH Key**: A public SSH key for the Linux Virtual Machine.

## Deployment

### 1. Initialize Terraform

From the `terraform/` directory, run the following command to download the necessary providers and modules:

```bash
terraform init
```

### 2. Define Variables

Create a `terraform.tfvars` file in the `terraform/` directory (or edit the file if it already exists) to define the specific values for your deployment.

```hcl
# terraform.tfvars - Example

resource_group_name = "rg-vpn-privateaccess"
location            = "East US"
vnet_name           = "vnet-vpn-main"
vnet_address_space  = ["10.0.0.0/16"]

gateway_subnet_name     = "GatewaySubnet"
gateway_subnet_prefix   = ["10.0.1.0/24"]
internal_subnet_name    = "snet-Internal"
internal_subnet_prefix  = ["10.0.2.0/24"]

vm_username             = "azureuser"
vm_ssh_public_key       = "ssh-rsa AAAAB3NzaC1yc2EA..." # Your public SSH key

storage_account_name       = "stvpnprivatefiles" # Must be globally unique
storage_account_share_name = "private-share"

# IMPORTANT: Replace with the public key data (Base64) of your VPN root certificate
vpn_p2s_root_certificate_data = "MIIF5zCCA8+gAwIBAgIQY29f2p71w4mY7I13jXN37D..."
```

### 3. Review the Execution Plan

Generate a plan to see what resources Terraform will create:

```bash
terraform plan
```

Make sure to review the output to confirm that the following key components will be created:

- A Virtual Network Gateway and a Public IP.
- A VNet with the Gateway Subnet and Internal Subnet.
- A Linux VM in the Internal Subnet with IP `10.0.2.4`.
- A Storage Account with public access disabled and an associated Private Endpoint.

### 4. Apply the Deployment

Apply the confirmed changes:

```bash
terraform apply
```

Confirm with `yes` when prompted.

> ⏱️ **Note:** The deployment of the Virtual Network Gateway can take up to **45–60 minutes** to complete.

## Post-Deployment and Verification

Once Terraform completes successfully, follow these steps to verify private access:

### 1. Configure and Connect the VPN Client

1. From the Azure Portal, navigate to your Virtual Network Gateway and download the VPN client profile.
2. Use the profile information and your previously generated client certificate to configure the VPN client on your Linux machine (e.g., using OpenVPN or strongSwan).
3. Connect to the VPN. You should get an IP from the range configured in the Gateway's P2S (by default, Terraform will use `172.16.201.0/24`).

### 2. Verify Access to the Virtual Machine

From your local machine (now connected via VPN), attempt to connect via SSH to the Linux VM using its private IP (`10.0.2.4`).

```bash
ssh azureuser@10.0.2.4
```

If the connection is established, you have verified the "Secure Access with SSH" shown in the architecture.

### 3. Verify Access to the Storage Account

To verify private access to the Storage Account (SMB share Mount):

1. Get the mounting command for Azure Files for SMB (you will find this in the Azure portal → **Storage Account** → **File shares** → **Your share** → **Connect** → **Linux**).

   > **Note:** Since public access is disabled, DNS resolution for the Storage Account FQDN (`stvpnprivatefiles.file.core.windows.net`) must resolve to the Private Endpoint's private IP (typically `10.0.2.5`). This is managed by the private DNS zone created by Terraform.

2. From the Linux VM, execute the mount command. You should be able to mount the share and access the files privately.

## Resource Cleanup

To destroy all resources created by this project, run the following command:

```bash
terraform destroy
```

Confirm with `yes`. This process will remove the VNet, VM, Storage Account, and the Virtual Network Gateway.
