I initially built a simple Service Desk Workflow in the Azure Portal Using Logic Apps. It uses an HTTP trigger to recieve a support ticket, then processes that data and writes it into Azure Blob Storage

I've now been trying to recreate the same workflow locally using the Logic Apps Local CLI. 
I'm currently trying to configure the environment and connections so that I can continue to write the data to my blob storage

When you previsouly created logic apps? Did you use the logic apps desginer to create the worklow or did you desgin them in json?

What benefits do you see of using Logic Apps Locally?


Setting up the Environement

az login

az deployment group create --resource-group <rg-name-here> --template-file setup-env.bicep

Blob Service is always expected to be name 'default' - anything else failes

Storage Account pattern to remember:
Storage Account
 └── Blob Service       (MUST be named 'default')
      └── Container     (your custom name goes here)

// Creates the workflow (needs to be an empty folder)
az logicapp project create --path . --workflow service-desk


Tried writing workflow in json,

I ran into configuration issues

I had built a workflow that uses my azure account storage whereas the logic app runtime i created with cli expected local developement storage.