# ADR-0001: Vault-configuratie als aparte OpenTofu-repo (2000_vault_config)

## Status

**Proposed** (2026-08-15) — vereist review en akkoord.

Deze ADR staat in `3000_database_migrations` omdat de vraag hier opkwam (deze
repo haalt zijn DB-credentials uit Vault). De beschreven repo `2000_vault_config`
staat er los van; deze notitie legt alleen de afweging vast.

## Context

De configuratie van het Vault-cluster staat vandaag verspreid en in twee
verschillende vormen:

- **Ansible** in `3.vault_cluster` (`roles/vault_policies`): secret engines,
  AppRole-auth + rollen, ACL-policies, password policies, audit devices en de
  KV-seed-paden.
- **Ansible** in `5.k8s_bootstrap` (`roles/vault_kubernetes_auth`): de
  Kubernetes-auth-methode, config en rollen/policies voor pods.
- **OpenTofu** in `5.k8s_bootstrap/terraform/vault`: een KV-mount plus een aantal
  applicatie-secrets — maar op een **afwijkende mount** (`data`, KV v1) terwijl
  de consumenten `secret/data/...` (KV v2) lezen.

- **Trigger:** de vraag of het verstandig is Vault declaratief met OpenTofu te
  beheren, in een eigen repo.
- **Impact scope:** `3.vault_cluster`, `4.server_infra`, `5.k8s_bootstrap`,
  `6.k8s_platform`, en indirect elke consument (backend, Grafana, ArgoCD,
  server-infra nodes).
- **Urgentie:** de dubbele bron (Ansible + divergente OpenTofu) is een reële bron
  van drift; de fase-5 `data`-mount sluit niet aan op wat de backend leest.

## Decision

1. **Aparte repo `2000_vault_config`** wordt de enige bron van waarheid voor de
   *configuratie* van Vault (engines, auth-methods, policies, password policies,
   audit devices, KV-seed).
2. **OpenTofu** met de `hashicorp/vault`-provider beschrijft die configuratie.
3. **De Vault-server zelf blijft `3.vault_cluster`.** Deze repo praat met het
   bestaande, al draaiende cluster achter de HAProxy VIP. Deploy en configuratie
   zijn gescheiden.
4. **Toepassen via een CI/CD-job** (of lokaal met een kortlevend `VAULT_TOKEN`
   uit de omgeving), **niet** als langlopende pod.
5. **State in een versleutelde remote backend**, nooit in git. Het *type* backend
   (S3+KMS / GCS / Tofu Cloud) is bewust **later** te beslissen; tot dan lokale
   backend voor ontwikkelen.
6. **Canonieke mount is `secret` (KV v2).** De afwijkende fase-5 `data`-mount
   (KV v1) wordt na migratie opgeruimd.
7. **Placeholder-conventie:** elke concrete waarde staat als `"_"` en wordt met
   de hand ingevuld in een niet-gecommit `terraform.tfvars`.

### Wat NIET naar deze repo gaat

- De **VSO custom resources** (`VaultConnection`, `VaultAuth`,
  `VaultStaticSecret`) blijven in `6.k8s_platform` — dat is de consument-kant in
  Kubernetes, geen Vault-serverconfig.
- De dynamische **`database`-engine** blijft van `1000.database_cluster`; deze
  repo beheert alleen het leesrecht erop in een policy.
- **Runtime-acties** blijven in fase 3: admin-token-generatie en
  secret_id-aflevering per node (die bindt node-lokaal aan het wg_ip).

## Rationale

- **Ownership & RBAC:** wie policies wijzigt ≠ wie servers uitrolt of migraties
  schrijft. Een eigen repo geeft een eigen review-flow en audit-trail voor
  security-gevoelige changes.
- **Eén bron van waarheid:** de huidige split (Ansible in fase 3/5 + divergente
  tofu in fase 5) veroorzaakt drift. Consolidatie op één declaratieve module
  haalt die tweedeling weg.
- **Scheiding deploy/config:** voorkomt de kip-en-ei bij bootstrap — Vault draait
  al (fase 3) voordat deze repo hem configureert.
- **Geen pod:** OpenTofu is een batch-actie (plan→apply), geen daemon. Een
  reconciliation-loop hoort bij een operator of GitOps, niet bij een zelfgebouwde
  pod.

## Consequences

### Positive

- Vault-config op één plek, declaratief, reviewbaar per policy.
- De fase-5 mount-inconsistentie wordt zichtbaar en oplosbaar.
- Minder verborgen runtime-logica; de gewenste eindstaat staat in code.

### Negative

- **Data staat tijdens de migratie op twee plekken** (Ansible in fase 3/5 én
  OpenTofu hier). Dat is een bewust geaccepteerde overgangstoestand: OpenTofu
  wordt de bron, de Ansible-config wordt daarna teruggetrokken.
- Extra coördinatie tussen repo's (paden en policies moeten in de pas blijven met
  de consumenten in fase 4/5/6).
- Een `import`-stap is nodig om de bestaande, al-aangemaakte Vault-objecten onder
  OpenTofu-beheer te brengen zonder ze opnieuw aan te maken.

## Alternatives Considered

### Alternatief 1: Vault-config in Ansible laten (status quo)
Verworpen: houdt de tweedeling en de drift in stand; geen eigen review-boundary.

### Alternatief 2: Een pod die OpenTofu in een lus draait
Verworpen: anti-patroon. OpenTofu is geen daemon; drift-correctie hoort bij een
operator of GitOps.

### Alternatief 3: Config bij de Vault-server in `3.vault_cluster`
Verworpen: mengt serverbeheer met configuratie en houdt de RBAC-grens vaag.

## Open punten (vereisen een beslissing)

- **State-backend-type** — nog te kiezen (zie `backend.tf`).
- **Secrets-uitlevering aan apps** — de wens is **External Secrets Operator**,
  maar vandaag draait **Vault Secrets Operator** (VSO) in fase 5/6. De
  Kubernetes-auth rollen/policies in deze repo bedienen nu VSO. Overstappen naar
  ESO is een **aparte migratie** en blokkeert deze repo niet.
- **Fase-5 `data`-mount (KV v1)** — opruimen na migratie naar `secret` (KV v2).
- **`import`-plan** — welke bestaande objecten wanneer onder tofu-beheer komen.

## References

- Nieuwe repo: `2000_vault_config` (OpenTofu-scaffold)
- Vault-eigendom: `3.vault_cluster/CLAUDE.md`
- Kubernetes-auth: `5.k8s_bootstrap/roles/vault_kubernetes_auth`
- VSO-consumenten: `6.k8s_platform/base/argocd`, `base/vault-auth`
- Padoverzicht: `3.vault_cluster/CLAUDE.md` ("HashiCorp Vault - padoverzicht")

## Status History

| Datum | Status | Notitie |
|------|--------|-------|
| 2026-08-15 | Proposed | Opgesteld n.a.v. de vraag over Vault-beheer met OpenTofu |
