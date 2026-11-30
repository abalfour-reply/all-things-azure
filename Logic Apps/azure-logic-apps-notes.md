# Azure Bicep – `resourceGroup()` & Deploying Bicep Files

> **AZ-104 Study Notes** | Topic: Infrastructure as Code – Azure Bicep

---

## Overview

These notes cover two common points of confusion when working with Azure Bicep:

1. How and when the `resourceGroup()` function is resolved.
2. How to reference an existing resource group when deploying a Bicep file.

---

## 1. How `resourceGroup()` Works

### Key Concept

`resourceGroup()` is **NOT** resolved at CLI time or at Bicep compilation time. It is resolved **at deployment time by Azure Resource Manager (ARM)** on the server side.

### The Resolution Flow

| Step | What Happens | Where It Happens |
|------|-------------|-----------------|
| **1. CLI call** | You run `az deployment group create --resource-group myRG --template-file main.bicep` | Your local machine |
| **2. Bicep compilation** | Bicep is transpiled to an ARM JSON template. `resourceGroup().location` becomes the ARM template function `[resourceGroup().location]` — **still not evaluated** | Your local machine |
| **3. ARM deployment** | ARM receives the JSON template, looks up the target resource group (`myRG`), and resolves `[resourceGroup().location]` to a concrete value (e.g. `westeurope`) | **Server-side (ARM)** |
| **4. Parameter default is set** | The `location` parameter receives the resolved value and resources are provisioned | **Server-side (ARM)** |

### Important Details

- The CLI command **indirectly** determines the value by selecting the resource group, but the actual resolution happens **server-side in ARM**.
- `resourceGroup()` is an **ARM runtime function**, not a Bicep compile-time value.
- Since `location` is a parameter with a **default** value, it can be **overridden** at deployment time:

```bash
az deployment group create \
  --resource-group myRG \
  --template-file main.bicep \
  --parameters location='eastus'
```

> **Note:** When you override the parameter, `resourceGroup().location` is never used — ARM skips the default entirely.

---

## 2. Referencing Your Resource Group at Deployment Time

### Key Concept

You do **NOT** reference the resource group inside the Bicep file. You specify it in the **CLI command** when deploying.

- **Bicep file** → defines **what** to deploy.
- **CLI command** → defines **where** to deploy (which resource group).

### The Deployment Command

```bash
az deployment group create \
  --resource-group <your-resource-group-name> \
  --template-file <your-file>.bicep
```

This is called a **resource-group-scoped deployment** — the `--resource-group` flag tells ARM which resource group to deploy into, and all resources in the Bicep file are created inside it.

### Prerequisites Checklist

Before running the deployment command, ensure the following:

- [ ] **Logged in** — Run `az login` to authenticate.
- [ ] **Correct subscription selected** — If you have multiple subscriptions:
  ```bash
  az account set --subscription <subscription-id-or-name>
  ```
- [ ] **Resource group exists** — The target resource group must already exist. Create one if needed:
  ```bash
  az group create --name myRG --location westeurope
  ```

---

## Key Takeaways

| Concept | Detail |
|---------|--------|
| **Bicep file purpose** | Defines *what* to deploy (resources, parameters, variables) |
| **CLI command purpose** | Defines *where* to deploy (resource group, subscription) |
| **`resourceGroup()` resolution** | ARM runtime function — resolved server-side, not at compile time |
| **Standard deployment type** | Resource-group-scoped via `az deployment group create` |
| **Parameter defaults** | Can always be overridden at deployment time with `--parameters` |
| **Resource group requirement** | Must exist *before* deployment; it is not created by the Bicep file |

---

## Quick-Reference: Full Deployment Workflow

```bash
# 1. Log in
az login

# 2. Set subscription (if needed)
az account set --subscription "My Subscription"

# 3. Create the resource group (if it doesn't exist)
az group create --name myRG --location westeurope

# 4. Deploy the Bicep file
az deployment group create \
  --resource-group myRG \
  --template-file main.bicep

# 4b. (Optional) Override the location parameter
az deployment group create \
  --resource-group myRG \
  --template-file main.bicep \
  --parameters location='eastus'
```

---

> **AZ-104 Exam Tip:** Remember that Bicep is a **declarative** language — you describe the desired state, and ARM figures out how to get there. The separation between the template (what) and the command (where) is a fundamental concept tested on the exam.