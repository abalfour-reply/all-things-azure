# Azure Service Bus Queue Lab

## Objective

The aim of this lab was to build a practical understanding of Azure Service Bus by deploying and interacting with a Service Bus queue rather than relying only on previous reading.

The scenario used throughout the lab was an insurance quoting system:

> An insurance website receives quote requests. The website should not need to wait while each quote is processed. Instead, it places the request onto Service Bus and a backend service can process it independently.

The main learning objective was to understand how Service Bus enables this decoupling, particularly how messages are sent, queued, received, locked, retried and eventually dead-lettered.

---

## Architecture / Overview

The lab used the following basic architecture:

**Resource Group → Service Bus Namespace → Queue**

Resources created:

- Resource group: `rg-integration-learning`
- Region: `East US`
- Service Bus namespace: `sb-integration-alex`
- Queue: `quotes`

Conceptually, the eventual application architecture would be:

**Producer → Service Bus `quotes` queue → Consumer**

The producer can submit a quote without waiting for the consumer to process it. Service Bus holds the message until a consumer is ready.

The **Service Bus namespace** acts as the boundary/container for the messaging infrastructure. Messaging entities such as queues are created within it.

---

## Technologies and Services Used

- Azure
- Azure Service Bus
- Azure Portal
- Service Bus Explorer
- JSON

Terraform and Bicep were identified as future deployment methods, but were not used during this part of the lab.

---

# What I Did

## Created the Azure resources

I started by creating the resource group:

`rg-integration-learning`

in **East US**.

My intended hierarchy was:

```text
rg-integration-learning
└── sb-integration-alex
    └── quotes
```

I initially searched the Azure Marketplace for "namespace" and found an **Event Grid Namespace**. This was not the resource required for the lab.

I instead located **Service Bus** and created the Service Bus-specific namespace `sb-integration-alex`.

I initially selected the **Basic** pricing tier and left the remaining values at their defaults.

Inside the namespace, I then created the queue:

`quotes`

I noticed that queues were available while topics were greyed out. This led to learning that the Basic tier supported what I needed for queue experimentation, but topics and subscriptions would require moving to Standard or Premium.

## Sent my first messages

After creating the queue, I used **Service Bus Explorer** to interact with it.

I selected **Send messages** and placed a JSON message into the message body. The JSON used for `q001` is also stored in my Git repository.

The first attempt failed with:

```text
ServiceBusError: ExpiredToken: The token is expired.
Expiration time: '2026-11-30 14:09:54Z'
```

The Azure Portal tab had been left open while I went for lunch. I suspected the authentication token had expired during that time.

After refreshing the Portal page, I sent the message again successfully.

The queue message count increased. I sent another message to confirm that the queue count incremented as additional messages were added.

## Inspected messages with Peek

I initially hesitated to use **Peek** because I wasn't sure whether doing so would remove the message from the queue.

I tested it using **Peek next messages** and was able to see both messages.

After refreshing the page and selecting **Peek next messages** again, no messages appeared. However, selecting **Peek from start** displayed them again.

This helped establish that **Peek is non-destructive**. It is effectively an inspection/debugging operation and does not consume or delete the message.

The "next" behaviour relates to the position from which messages are being browsed. This makes sense for large queues where, for example, I may want to inspect one set of messages and then continue to the next set rather than repeatedly returning to the beginning.

## Received messages

After understanding Peek, I moved from **Peek mode** into **Receive mode** in Service Bus Explorer.

I was presented with two receive options:

- `PeekLock`
- `ReceiveAndDelete`

I started with **PeekLock**.

PeekLock means Service Bus delivers the message to a consumer but temporarily locks it so another consumer cannot process the same message while the current consumer is working on it.

After receiving a message with PeekLock, the available settlement actions included:

- Complete
- Abandon
- Defer
- Dead-letter

At one point these actions were greyed out. My assumption during the lab was that the message lock had expired.

I subsequently refreshed and successfully completed another message.

## Investigated lock expiration and redelivery

Lock expiration caused some confusion during the lab.

I observed cases where a message's lock expired, but the message did not immediately become visible when I attempted another receive.

I experimented with:

- receiving a message;
- allowing its lock to expire;
- attempting another receive;
- going back to Peek;
- checking sequence numbers;
- sending additional messages.

One important distinction became clearer:

**Sending the same message content again creates another Service Bus message.**

The newly sent messages received different/increasing sequence numbers.

By contrast, an unsuccessfully processed message whose lock expires can become available for delivery again without being a newly sent message.

I was not able to establish precisely why there could be a delay between the lock expiring and the message becoming available through Service Bus Explorer.

This remains an area worth revisiting.

## Tested settlement actions

I investigated the different actions available after receiving a message using PeekLock.

### Complete

**Meaning:** Processing succeeded.

The message is removed from the queue.

### Abandon

**Meaning:** Processing failed for now.

The current lock is released and the message can become available for another processing attempt.

### Defer

**Meaning:** Do not process this message now, but retain it for later.

The message remains available for explicit later handling rather than normal immediate processing.

### Dead-letter

**Meaning:** The message should no longer be processed through the normal queue.

The message is moved into the Dead-Letter Queue for investigation or explicit handling.

## Clarified the message lifecycle

A useful clarification from the lab was that selecting **Send Message** means the message has already been sent to Service Bus.

The lifecycle is therefore:

**Send → Queued/Available → Receive → Process → Settle**

Peek isn't a prerequisite to receiving a message.

It is primarily a way to inspect queued messages without processing them.

With PeekLock, a more detailed lifecycle is:

**Send → Available → Receive with PeekLock → Locked → Complete/Abandon/Defer/Dead-letter**

If the consumer does not settle the message before the lock expires, the message can subsequently become available for another delivery attempt.

## Investigated message history

I asked whether Service Bus could be used to view historical messages after they had been processed.

My resulting understanding was that Service Bus is primarily a **message broker rather than a historical message store**.

If the business required a persistent record of the message or its processing outcome, another component would need to store that information.

For example:

```text
Producer
    ↓
Service Bus
    ↓
Consumer
    ↓
SQL / Cosmos DB / Storage
```

This separates reliable message delivery from historical/business-data retention.

## Tested repeated deliveries and the Dead-Letter Queue

To investigate repeated processing failures, I modified the queue settings so that:

- Lock duration was reduced to approximately 30 seconds.
- Maximum delivery count was reduced for easier testing.

I repeatedly allowed messages to go through unsuccessful delivery attempts.

The delivery count increased between attempts.

After spending some time away from the queue and returning, I found that the messages had moved into the **Dead-Letter Queue (DLQ)**.

The dead-lettered message showed a delivery-related reason indicating that it had exceeded the permitted number of delivery attempts.

The observed reason was:

```text
MaxDeliveryCountExceed
```

with the description:

```text
Message could not be consumed after 4 delivery attempts.
```

This demonstrated that the DLQ acts effectively as a separate holding area for messages that Service Bus can no longer process through the normal queue.

From there, the message can be investigated and explicitly handled.

## Tested ReceiveAndDelete

Finally, I tested **ReceiveAndDelete**.

Its behaviour was much more direct than PeekLock: receiving the message removes it rather than placing it under a lock while processing takes place.

This highlighted the difference between receiving a message with the opportunity to settle it after processing and immediately consuming/removing it.

---

# Code and Commands

No Azure CLI, PowerShell, Bicep or Terraform was actually used in this portion of the lab.

JSON was used as the Service Bus message body. The `q001` example is stored separately in my Git repository.

---

# Problems and Troubleshooting

## Selected Event Grid Namespace instead of Service Bus

### What happened

While searching for a namespace in the Azure Marketplace, I selected **Event Grid Namespace** and wasn't sure whether this was the correct resource.

### Cause

Azure Event Grid and Azure Service Bus both use the concept/name "namespace", but they are different Azure messaging services.

### Resolution

I located the dedicated **Service Bus** resource and created a Service Bus namespace instead.

### What I learned

"Namespace" is not by itself enough to identify the Azure service. In this lab, the namespace had to be specifically an **Azure Service Bus namespace**.

## Topics were greyed out

### What happened

After creating `sb-integration-alex`, I could create a queue but the option for topics was unavailable.

### Cause

I had selected the **Basic** Service Bus pricing tier. Topics and subscriptions require functionality beyond the Basic tier.

### Resolution

This was identified as a tier limitation. The lab continued using queues.

### What I learned

Service Bus capabilities depend on the selected pricing tier. The tier therefore needs to be considered against the messaging pattern that the architecture requires.

## ExpiredToken when sending a message

### What happened

My first attempt to send a message through Service Bus Explorer returned:

```text
ServiceBusError: ExpiredToken: The token is expired.
Expiration time: '2026-11-30 14:09:54Z'
```

### Cause

The suspected cause was that the Azure Portal had been left open while I went for lunch and the authentication token expired.

### Resolution

I refreshed the Azure Portal page and retried the operation. The message was then sent successfully.

### What I learned

The failure wasn't caused by the Service Bus message or queue configuration. Authentication/session state in Azure Portal can expire, particularly after the Portal has been left open.

## Peek Next appeared to lose messages

### What happened

After using **Peek next messages**, I refreshed and used it again but couldn't see the messages.

Using **Peek from start** displayed them again.

### Cause

Peek is non-destructive. "Peek next" continues inspection from the current browsing position rather than continually returning the same messages.

### Resolution

Using **Peek from start** allowed me to inspect the messages again.

### What I learned

Peeking does not mean consuming. The position used while browsing messages should not be confused with the actual state of those messages in the queue.

## Confusion around expired locks and redelivery

### What happened

After receiving messages with PeekLock and allowing the locks to expire, I expected the messages to become immediately receivable again.

This wasn't consistently what I observed in Service Bus Explorer.

At other times, messages did become receivable again after waiting or interacting with the queue.

### Cause

Not conclusively established during the lab.

I established that lock expiration and a subsequent delivery are separate parts of the lifecycle, but I did not establish exactly why Service Bus Explorer sometimes appeared to take longer before presenting the message for receive again.

### Resolution

Unresolved.

I repeated the experiment several times and compared sequence numbers to distinguish newly sent messages from messages becoming available again.

### What I learned

A lock expiring should not be thought of as Service Bus "resending" a brand-new message. The existing message can become available for another delivery attempt.

I should revisit the exact timing and behaviour using an actual continuously running consumer rather than relying solely on Service Bus Explorer.

---

# Questions I Asked

## Resolved Questions

### Is Event Grid Namespace the correct namespace?

**Original question:**  
"When selecting namespace I see that it is for Event Grid, is this the wrong service?"

**Answer:**  
Yes. Event Grid Namespace belongs to Azure Event Grid. This lab required an Azure Service Bus namespace.

**My resulting understanding:**  
Multiple Azure messaging services use the concept of namespaces, so the namespace must belong to the specific service being deployed.

### Why are topics greyed out?

**Original question:**  
"What if I wanted topics? Topics is greyed out."

**Answer:**  
The namespace was using the Basic pricing tier, which did not provide the topics/subscriptions functionality needed for that messaging pattern.

**My resulting understanding:**  
Pricing tier affects available Service Bus capabilities.

### How do I get a message into Service Bus?

**Original question:**  
"How do I get the message into the service bus?"

**Answer:**  
Service Bus Explorer can be used to send a message directly to the queue. I used **Send Message** and supplied a JSON body.

**My resulting understanding:**  
For learning and troubleshooting, Service Bus Explorer can act as the producer without initially requiring me to build an application.

### What does Peek do?

**Original question:**  
"Why does it do this and what does peek message actually do?"

**Answer:**  
Peek is a non-destructive inspection operation. It allows messages to be viewed without receiving/removing them from the queue.

**My resulting understanding:**  
Peek should be thought of as inspection/debugging rather than message processing.

### What do the different settlement actions do?

**Original question:**  
"What do the different actions do?"

**Answer:**

- **Complete:** processing succeeded; remove the message.
- **Abandon:** processing failed for now; release the lock so it can be attempted again.
- **Defer:** retain the message for explicit later processing.
- **Dead-letter:** remove the message from normal processing and move it to the DLQ.

**My resulting understanding:**  
Receiving a message under PeekLock does not itself determine the final outcome. A consumer can explicitly tell Service Bus what should happen after attempting to process the message.

### What happens when I click Send Message?

**Original question:**  
"Clarifying - When I add a message into the queue, we can peek it but not receive it (until it is sent)."

**Answer:**  
Clicking **Send Message** means the message has already entered the queue and is available for consumers.

**My resulting understanding:**

The basic lifecycle is:

**Send → queue → receive → process → settle**

Peek is optional inspection and is not part of the required processing lifecycle.

### Can Service Bus provide message history?

**Original question:**  
"Is there a way to view message history?"

**Answer:**  
Not as a historical archive of completed messages. Service Bus is a message broker.

If business-level history needs to be retained, another component such as SQL, Cosmos DB or Storage should persist that information.

**My resulting understanding:**  
Message transport and historical data retention are separate architectural responsibilities.

### What happens after a message reaches the Dead-Letter Queue?

**Original question:**  
"What can we do now that it's in the dead-letter queue?"

**Answer:**  
The DLQ separates problematic messages from normal processing so that they can be investigated and explicitly handled.

**My resulting understanding:**  
Dead-lettering is not the same as deleting a message. It is a mechanism for isolating messages that require investigation or intervention.

## Outstanding Questions

### Why doesn't a message always appear immediately after its PeekLock expires?

During testing, messages sometimes did not become immediately visible through Receive mode after their lock expired.

The exact reason for the observed timing was not established.

This would be useful to investigate using a real continuously running Service Bus consumer rather than relying only on the behaviour of Service Bus Explorer.

### Exact Max Delivery Count behaviour

During the DLQ experiment, my notes contain differing values around the configured maximum delivery count and the observed dead-letter behaviour.

The dead-letter message reported:

```text
Message could not be consumed after 4 delivery attempts.
```

This should be tested again deliberately so I can clearly correlate:

**Configured Max Delivery Count → Delivery Count → transition into DLQ**

---

# Key Concepts Learned

## Service Bus decouples producers and consumers

The producer does not have to wait for the consumer to be ready.

A message can be placed on Service Bus and held until a consumer can process it.

This creates a boundary between the two components and is the key reason Service Bus fits the insurance quote scenario.

## A namespace contains messaging infrastructure

`sb-integration-alex` provides the namespace within which messaging entities such as the `quotes` queue exist.

The namespace should not be confused with an Event Grid namespace.

## Sending, peeking and receiving are different operations

**Send** places a message into the queue.

**Peek** inspects the message without consuming it.

**Receive** delivers the message to a consumer for processing.

These initially felt like variations of the same operation, but the lab established that they serve different purposes.

## PeekLock separates delivery from successful processing

Receiving a message does not necessarily mean processing succeeded.

With PeekLock, the message is temporarily locked while the consumer attempts its work.

Only after the consumer decides what happened does it settle the message using operations such as Complete or Abandon.

This provides a safer processing model than assuming that delivery equals successful processing.

## Lock expiration can lead to redelivery

If a consumer receives a message but doesn't successfully settle it before the lock expires, the existing message can become available for another delivery attempt.

This should not be thought of as the producer sending another copy of the message.

Sending another message creates a new message and produces a new sequence number.

## Delivery count records repeated delivery attempts

When messages repeatedly failed to be successfully consumed, I observed their delivery count increasing.

This gives Service Bus a mechanism for identifying messages that repeatedly fail processing.

## Dead-lettering isolates problematic messages

Once the allowed delivery attempts were exhausted during my experiment, the messages were moved out of the normal queue and into the DLQ.

The observed dead-letter reason was:

```text
MaxDeliveryCountExceed
```

This prevents repeatedly failing messages from remaining indefinitely in the normal processing path while retaining them for investigation.

## Service Bus is not a historical data store

Once successfully processed messages are removed, Service Bus is not intended to provide a permanent business history of them.

If message history is important, the solution needs a separate persistence mechanism such as SQL, Cosmos DB or Storage.

---

# Things to Revisit

- Reproduce lock expiry and redelivery using an actual Service Bus consumer rather than Service Bus Explorer.
- Verify exactly how configured **Max Delivery Count** maps to observed delivery count and dead-letter behaviour.
- Explore **Default Message Time to Live (TTL)** and what happens when a message expires.
- Explore deferred-message retrieval in more detail.
- Investigate the operational process for inspecting, correcting and resubmitting dead-lettered messages.
- Compare **PeekLock** and **ReceiveAndDelete** failure scenarios using an actual consumer.
- Move to the Standard tier and explore **topics and subscriptions**.
- Investigate how Azure Monitor and Log Analytics provide operational visibility without acting as a business-message archive.
- Recreate the infrastructure using Bicep and Terraform as originally planned.

---

# Key Commands / Syntax

No CLI, PowerShell, Bicep or Terraform commands were used in this lab.

The most useful Service Bus processing pattern to remember is:

```text
Send
  ↓
Available in queue
  ↓
Receive using PeekLock
  ↓
Temporarily locked
  ↓
Process
  ├── Complete    → remove
  ├── Abandon     → make available again
  ├── Defer       → retain for explicit later processing
  └── Dead-letter → move out of normal processing
```

A message that is not settled before its lock expires can later become available for another delivery attempt.

---

# Final Takeaways

Azure Service Bus provides reliable messaging between components that should not need to communicate synchronously.

The main thing I understand better after this lab is the **lifecycle of a queued message**.

A producer sends a message to Service Bus. The queue retains it independently of the producer. Peek allows the message to be inspected without processing it. A consumer can then receive it using PeekLock, process it and explicitly tell Service Bus whether processing succeeded.

The distinction between **delivery and successful processing** is important. Receiving a message doesn't automatically mean that the work represented by the message succeeded.

PeekLock provides time for that processing to occur. Complete confirms success, while Abandon, Defer and Dead-letter provide different ways of handling messages that weren't successfully processed normally.

I also observed that repeatedly unsuccessful messages don't necessarily disappear. Delivery attempts are tracked and messages that can't be successfully processed can eventually be isolated in the Dead-Letter Queue.

Finally, Service Bus should not be treated as a historical database. Its responsibility is messaging. If an application needs a permanent record of quotes or processing outcomes, that history should be persisted separately.

Some uncertainty remains around the exact timing I observed when locks expired and messages subsequently became available for receive again. This should be revisited with a real consumer.

# Suggested Next Steps

1. **Topics and subscriptions**  
   Upgrade/use an appropriate Service Bus tier and build a `quote-events` topic with multiple subscriptions to compare publish/subscribe messaging with the `quotes` queue.

2. **Build a real consumer**  
   Replace manual receiving through Service Bus Explorer with a small application or Azure Function so lock handling, settlement and redelivery can be observed under a continuously running consumer.

3. **Integrate with Logic Apps**  
   Use the Service Bus queue or topic as a trigger/input for a Logic App, connecting this lab with the Logic Apps work already completed.

4. **Infrastructure as Code**  
   Recreate `sb-integration-alex`, `quotes`, and subsequent messaging entities using Bicep and then Terraform, as originally intended, to compare Azure-native and provider-based infrastructure deployment.
