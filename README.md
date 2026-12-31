# Enterprise Security Lab

**Design and documentation · VMware Workstation · 14 planned VMs**

I designed this lab to study how identity services, network segmentation and central logging interact in a small enterprise environment. This is a summary of my build guide. Deployment and end-to-end testing are pending verification.

[Deutsch · Das Lab schrittweise planen, aufbauen und prüfen](Nachbau.md)

## Architecture

```mermaid
flowchart TB
    N[Segmented lab network] --- C[Windows clients]
    N --- I[Directory and certificate services]
    N --- S[File and database services]
    N --- A[Administration]
    N --- W[Web services]
    C -. Events .-> M[Wazuh]
    I -. Events .-> M
    S -. Events .-> M
```

The diagram focuses on service dependencies and event collection. The full design also reserves a separate zone for training workloads.

## Validation plan

| Stage | What to verify | Evidence to collect |
| --- | --- | --- |
| Network | Each client receives the intended network configuration | Address, gateway and resolver checks |
| Identity | A test user can sign in and receives the expected policies | Sign-in result and policy report |
| Certificates | A test device obtains a certificate from the lab CA | Issuer and validity period |
| Access control | A test account can read its assigned share and is denied access to an unrelated share | Expected and observed permissions |
| Monitoring | A routine test sign-in appears in Wazuh | Matching timestamp, event type and source |
| Recovery | An isolated test client can return to a checkpoint | Repeated baseline checks |

## Example acceptance test

**Question** — Can a support technician trace a routine sign-in from a workstation to the central event view?

Use a synthetic account on a lab workstation. Record the sign-in time and compare the local event with the event received by Wazuh. A pass requires the same account, host and event type in both views. If the event is missing, check clock synchronization, local audit settings and agent status separately.

**Status** — Planned. Results will be recorded after the lab has been built and tested.
