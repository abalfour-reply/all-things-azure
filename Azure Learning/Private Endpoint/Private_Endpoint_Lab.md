# Azure Key Vault Private Endpoint Lab

## Objective

Build a Key Vault that is initially reachable through its public endpoint, disable public network access, and then provide private access from a Windows VM in an Azure virtual network. Use Azure Bastion to reach the VM without giving it a public IP address.

The intended end-to-end path was:

**My PC → Azure Portal → Azure Bastion → Windows VM → Key Vault private endpoint → Key Vault**

A secondary objective emerged during the lab: provide the VM with outbound internet connectivity so I could open the Azure Portal from inside Windows.

## Architecture / Overview

I built the environment in resource group `rg-private-endpoint-lab` using the Azure Portal.

| Component | Recorded configuration or purpose |
| --- | --- |
| Resource group | `rg-private-endpoint-lab` |
| Virtual network | Address space `10.0.0.0/16` |
| `MainSubnet` | `10.0.1.0/24`; VM and Key Vault private endpoint |
| `AzureBastionSubnet` | `10.0.2.0/26`; reserved for Azure Bastion |
| Key Vault | Stores the test secret; public network access subsequently disabled |
| Private endpoint | Targets the Key Vault; private IP allocated dynamically in the VNet |
| Private DNS | Integration selected when creating the private endpoint |
| Windows VM | Windows Server 2022 Datacenter, private networking, no public inbound RDP |
| Azure Bastion | Browser-based remote connection to the Windows VM |
| NAT Gateway | Associated with `MainSubnet` to provide outbound internet access |

**Different paths have different purposes:**

- **Administration:** My PC → Azure Portal/Bastion → VM over private RDP connectivity.
- **Private service access:** VM → private endpoint → Key Vault. The vault remains a managed Azure service outside the VNet; the private endpoint provides a private entry point.
- **Outbound internet:** VM → NAT Gateway → public services, including the Azure Portal.
- **Name resolution:** Private DNS integration is intended to resolve the Key Vault hostname to the private endpoint IP from within the VNet.

The architecture diagram I later created included resources labelled `kv-endpoint-lab`, `pe-key-vault-lab`, `vm-endpoint-lab`, `bs-endpoint-lab`, `vn-private-endpoint-lab` and `nat-pip`. These labels appeared in the diagram; not all were separately transcribed in the written deployment notes. The diagram still needed some refinement, particularly the placement of the NAT public IP and representation of private DNS.

## Technologies and Services Used

- Azure Portal
- Azure Resource Groups
- Azure Virtual Network and subnets
- Azure Key Vault, secrets and Azure RBAC
- Azure Private Link / Private Endpoint
- Azure Private DNS integration
- Azure Bastion
- Azure Windows Virtual Machine (Windows Server 2022 Datacenter)
- Azure NAT Gateway and outbound public IP
- Windows browser and PowerShell/network troubleshooting commands discussed during the lab

No Bicep, Terraform or Azure CLI deployment was recorded for this lab.

## What I Did

### 1. Prepared the network design

I reviewed the purpose of VNets, subnets and CIDR notation. I planned a `10.0.0.0/16` VNet with a `/24` workload subnet and a dedicated `/26` Bastion subnet.

I created `rg-private-endpoint-lab`, then created the VNet in the Portal. I chose not to enable Bastion automatically in the VNet security setup so I could deploy it separately later. I configured the subnets in the VNet's IP addressing section. The deployment succeeded, including `AzureBastionSubnet`, before Bastion itself existed.

### 2. Created Key Vault and a secret

I created the Key Vault with **Azure RBAC** for access control and initially allowed public network access.

When I tried to create a secret, the operation was denied by RBAC. I assigned myself the **Key Vault Administrator** role, after which I could create and view a secret in the Key Vault data plane.

I then disabled public network access and confirmed that I could no longer view the secret from my original public access path.

### 3. Created the Key Vault private endpoint

I created a private endpoint associated with the Key Vault, specifying the subscription and **Key Vaults** resource type. I selected the VNet/subnet, allowed dynamic private IP allocation, and left **private DNS integration** enabled.

My initial mental model was that a private endpoint resembles a network interface for a service. I refined this: the private endpoint is a network interface with a private IP in my VNet that provides access to the managed service; it does not mean the Key Vault itself is deployed inside the subnet.

### 4. Deployed a private Windows VM

I created a Windows Server 2022 Datacenter VM in `MainSubnet` with standard security and no special redundancy requirements for this small lab. I recorded the size as `F1as_v7` and used a local administrator account named `azureuser`.

I selected **no public inbound ports**, because the plan was to use Bastion instead of exposing RDP publicly. I left the disk and most other options at their defaults.

**Security note:** The original rough notes contained a VM password. It is deliberately omitted from this permanent document. If it was a real password, rotate it and avoid keeping credentials in OneNote or Git.

### 5. Deployed and used Bastion

I deployed Bastion into the dedicated `AzureBastionSubnet`. Deployment took longer than some of the other resources, so I waited for it to become ready.

From the VM page, I selected **Connect via Bastion** and chose the Bastion deployment. I was able to reach the VM through that path.

### 6. Investigated missing outbound internet access

Once inside the VM, I discovered that it did not have the internet connectivity needed for the Azure Portal test.

I created a **NAT Gateway**, configured its outbound public IP, and associated it with `MainSubnet` (not `AzureBastionSubnet`). After deployment, I recorded that internet connectivity was working.

I also had to allow the browser to access the local network; after doing so, I noted that the browser-based access worked. The notes do not isolate exactly which operation that browser permission affected.

### 7. Recorded the architecture and remaining verification

I created an Azure architecture diagram to show the VNet, subnets, Bastion, VM, Key Vault, private endpoint and NAT connectivity. Review of the diagram identified useful improvements: show the NAT Gateway separately from its public IP, avoid placing `nat-pip` inside `AzureBastionSubnet`, clarify an additional network-labelled resource, and represent private DNS if it was created.

**Verification boundary:** The notes explicitly confirm public secret access before lockdown, denial after disabling public access, Bastion access to the VM, and restored VM internet connectivity. They do **not** clearly record a final successful retrieval of the Key Vault secret from inside the VM. That final acceptance test remains to be documented.

## Code and Commands

The lab was performed mainly in the Azure Portal. The following PowerShell commands were discussed as useful connectivity tests; the notes do not contain their actual outputs or establish that each was executed.

### Check public HTTPS connectivity

```powershell
Test-NetConnection portal.azure.com -Port 443
```

Checks whether the VM can establish a TCP connection to the Azure Portal on port 443. Look for `TcpTestSucceeded : True`.

```powershell
Test-NetConnection 1.1.1.1 -Port 443
```

Tests outbound TCP connectivity to a public IP, independently of resolving a hostname. A failed test alone does not prove that all outbound internet access is unavailable.

### Check DNS resolution

```powershell
nslookup www.microsoft.com
```

Checks public DNS resolution. Resolving a name is not the same as proving HTTPS connectivity.

```powershell
nslookup <key-vault-name>.vault.azure.net
```

Run from inside the VM after substituting the real vault name. The result should ultimately resolve to the **private endpoint IP** if private DNS is correctly configured. Record the actual output when repeating the test.

No deployment scripts or configuration files were captured in the notes.

## Problems and Troubleshooting

### Secret creation denied by RBAC

- **What happened:** Attempting to create a secret returned: `The operation is not allowed by RBAC`.
- **Cause:** My permissions to manage the Azure resource did not automatically grant the Key Vault data-plane permissions required to manage secrets.
- **Resolution:** I assigned myself the `Key Vault Administrator` role and could then create and view the secret.
- **What I learned:** Resource management permissions (control plane) and permissions to access secrets (data plane) are distinct. For a future lab, I should compare narrower roles such as `Key Vault Secrets Officer` and `Key Vault Secrets User` rather than defaulting to administrator access.

### Secret unavailable after disabling public access

- **What happened:** After disabling Key Vault public network access, I could no longer view the secret from my original access path.
- **Cause:** The public network path was disabled, even though my identity's role assignment remained in place.
- **Resolution:** I created a private endpoint with private DNS integration and prepared a VM inside the VNet to test the private path. **Successful secret retrieval over that path was not explicitly recorded.**
- **What I learned:** Authorization answers *who may read the secret*; networking answers *whether the client can reach the vault*. Both are required.

### Uncertainty about Bastion setup and VM inbound ports

- **What happened:** I was unsure whether to enable Bastion during VNet creation, where to specify subnets, and whether to allow public RDP inbound to the VM.
- **Cause:** These were unfamiliar Portal and networking design choices, not deployment errors.
- **Resolution:** I created the subnets during VNet setup, deployed Bastion separately, and selected no public inbound ports on the VM.
- **What I learned:** Bastion uses a dedicated subnet and lets me administer a VM without assigning the VM a public IP or exposing RDP directly to the internet. The VM still needs permitted private RDP connectivity from Bastion.

### Bastion deployment took longer than expected

- **What happened:** Bastion was still deploying while other resources were ready.
- **Cause:** No specific delay or error was established. Bastion provisions managed connectivity infrastructure.
- **Resolution:** I waited and subsequently connected to the VM through Bastion.
- **What I learned:** Some managed Azure networking services take longer to provision than basic resources.

### VM had no internet connectivity

- **What happened:** After connecting through Bastion, I could not use the VM for the intended Azure Portal access test.
- **Cause:** The VM did not have a working outbound internet path. The notes do not capture a complete route/NSG/DNS diagnosis, so the precise original configuration limitation was not independently isolated.
- **Resolution:** I created a NAT Gateway with an outbound public IP and associated it with `MainSubnet`. I then recorded that internet access worked.
- **What I learned:** No public IP on the VM does not mean it cannot initiate outbound internet traffic. Bastion handles administration *into* the VM; NAT Gateway provides an outbound path from the workload subnet. NAT is not needed for the private Key Vault path itself.

### Browser local-network permission

- **What happened:** A browser permission prompt affected access during the VM-based test.
- **Cause:** Not established in the notes.
- **Resolution:** I allowed local-network access in the browser and recorded that it worked.
- **What I learned:** Browser permissions may affect the experience, but I should capture the exact prompt and affected destination next time before attributing a networking issue to it.

## Questions I Asked

### Resolved Questions

**Do I need to enable Azure Bastion while creating the VNet?**  
Not for this workflow. I created `AzureBastionSubnet` during VNet setup and deployed Bastion separately later. This made the components easier to understand individually.

**Where do I specify the subnets?**  
In the VNet's IP addressing configuration. I created the main workload subnet and the dedicated Bastion subnet within the overall VNet address range.

**Why can't I access secrets in a Key Vault I created?**  
Creating/managing the vault does not automatically grant secret data access. My role assignment fixed the RBAC error, demonstrating the control-plane/data-plane distinction.

**How can I test public access to the secret?**  
I could open the secret in the Azure Portal while public network access was enabled and my identity had sufficient permission. Disabling public access then prevented that original path.

**Should I allow public inbound ports for the VM?**  
No. I planned to connect through Bastion, so the VM did not need publicly exposed RDP.

**Do I need to manually connect Bastion, the VM and the private endpoint?**  
Not with a separate wiring operation. Bastion uses the VNet to reach the VM; the private endpoint was associated with Key Vault during creation. Correct subnet placement, DNS, routing and access permissions still matter.

**Do Bastion hosts take a while to deploy?**  
Mine took noticeably longer than some other resources, but it eventually became available and I connected successfully.

**Why does my private VM have no internet, and what does NAT Gateway do?**  
A private VM can use an explicit outbound service. Associating a NAT Gateway and public IP with `MainSubnet` restored outbound access in this lab without assigning the VM its own public IP.

**Where should NAT Gateway appear in my diagram?**  
As a separate resource associated with the workload subnet, not as an IP or host inside `AzureBastionSubnet`. Its public IP is a distinct resource.

### Outstanding Questions

- Can I now retrieve the secret from inside the VM while Key Vault public network access remains disabled? Capture the result and any exact error.
- Does `nslookup <key-vault-name>.vault.azure.net` resolve to the private endpoint IP inside the VM? What DNS zone and VNet link were actually created?
- What was the exact browser local-network permission prompt, and why did it matter?
- What outbound access setting or route originally prevented internet connectivity? Was the subnet configured as private?
- What precisely did I mean in the VM notes by “turned off network interface”? The VM's NIC must exist for connectivity, so this setting needs checking against the deployed configuration.
- Is `F1as_v7` the actual deployed VM size? Verify in the Portal rather than relying on the rough note.
- What did the additional `vnet-endpoint-lab` icon in the architecture diagram represent?
- Could I use a narrower Key Vault RBAC role for secret creation and reading?

## Key Concepts Learned

### VNet, subnet and CIDR

A VNet provides the private address space; subnets divide it into smaller address ranges. CIDR specifies the number of leading bits identifying the network. A **larger prefix number means fewer IPv4 addresses**.

| CIDR | Total IPv4 addresses |
| --- | ---: |
| `/16` | 65,536 |
| `/20` | 4,096 |
| `/22` | 1,024 |
| `/24` | 256 |
| `/25` | 128 |
| `/26` | 64 |
| `/27` | 32 |
| `/28` | 16 |
| `/29` | 8 |
| `/30` | 4 |
| `/32` | 1 |

For example, `10.0.0.0/16` spans `10.0.0.0` through `10.0.255.255`, while `10.0.1.0/24` spans `10.0.1.0` through `10.0.1.255`. Azure reserves five IP addresses per subnet, so a `/24` normally has **251 assignable IP addresses** for resources. A `/32` represents one IPv4 address, but that does not imply it is a deployable Azure subnet.

### Key Vault permissions versus network access

I encountered the two independent controls directly: RBAC initially prevented me from creating a secret, and later the network restriction prevented access through the public endpoint. Correct identity permissions alone do not bypass network restrictions.

### Private Endpoint versus the managed service

The private endpoint has a private IP in the VNet, but the Key Vault itself is still a managed service. Private Link enables access through that private entry point. This corrected my initial assumption that I might need to attach the VM directly to the Key Vault.

### Public and private DNS

My preparatory notes distinguished public DNS, which publishes internet-facing records, from private DNS, which resolves internal Azure names. For this lab, private DNS integration should let the VM use the normal Key Vault hostname while reaching its private endpoint. This expected behaviour still needs a recorded DNS test.

### Inbound administration versus outbound access

Bastion, NAT Gateway and Private Endpoint are not interchangeable:

- **Bastion:** Administer the private VM.
- **NAT Gateway:** Give the workload subnet an outbound internet path.
- **Private Endpoint:** Reach Key Vault through a private IP.

The VM does not need its own public IP for any of these paths.

## Things to Revisit

1. **Private DNS validation:** Inspect `privatelink.vaultcore.azure.net`, the VNet link, and the A record; compare with `nslookup` from the VM.
2. **End-to-end secret test:** Record the successful or failed result from the VM, including the Key Vault public-access setting and identity used.
3. **Least-privilege RBAC:** Compare `Key Vault Administrator`, `Key Vault Secrets Officer` and `Key Vault Secrets User`.
4. **Outbound networking:** Understand private subnets, NAT Gateway, NSGs and effective routes without assuming every connectivity failure has the same cause.
5. **Architecture diagram:** Correct NAT placement, label DNS and distinguish Bastion's public IP from NAT Gateway's public IP.
6. **Lab hygiene:** Use a dedicated test identity, remove stored credentials and clean up billable resources when finished.

## Key Commands / Syntax

| Command or notation | Why remember it |
| --- | --- |
| `Test-NetConnection portal.azure.com -Port 443` | Check HTTPS TCP reachability to the Portal from the VM. |
| `nslookup <key-vault-name>.vault.azure.net` | Check whether Key Vault resolves through the intended private DNS path. |
| `10.0.0.0/16` | VNet address space used in the lab. |
| `10.0.1.0/24` | Workload subnet containing the VM and private endpoint. |
| `10.0.2.0/26` | Dedicated Bastion subnet address range. |
| `AzureBastionSubnet` | Required subnet name for the traditional dedicated Bastion deployment. |

## Final Takeaways

- I built a VNet-based environment around a Key Vault and deliberately changed its public accessibility.
- I encountered and fixed an RBAC data-plane permission issue before testing network restrictions.
- I learned that a private endpoint supplies a private network entry point to Key Vault rather than placing the vault itself inside the VNet.
- I deployed a Windows VM without public inbound RDP and accessed it through Azure Bastion.
- I discovered that private inbound access and outbound internet access are separate concerns. Adding NAT Gateway to the workload subnet restored internet connectivity.
- I enabled private DNS integration, but I still need to record DNS resolution and successful retrieval of the secret over the private endpoint before marking the full lab objective as verified.
- My diagram is a useful record, but it should show NAT Gateway and its public IP outside the subnet boxes, associated with `MainSubnet`, and include the DNS relationship.

## Suggested Next Steps

1. **Complete the acceptance test:** From the Bastion-connected VM, resolve the vault hostname and retrieve the secret while public access is disabled. Save the outputs and any error messages.
2. **Test least privilege:** Use a dedicated lab identity with only the secret permissions required, and compare access from the VM versus my local PC.
3. **Experiment with outbound connectivity:** Inspect subnet private/outbound settings, NAT Gateway association and NSG rules; document what each controls.
4. **Rebuild with infrastructure as code:** Once the Portal setup is understood and verified, reproduce the architecture using Bicep or Terraform as a separate follow-up lab.
