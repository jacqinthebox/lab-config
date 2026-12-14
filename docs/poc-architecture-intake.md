---
type: Note
title: poc new
created: 2026-11-13
modified: 2026-11-13
draft: true
tags: []
---

# Architectuurintake

Onderdeel van VST05A-Uitvoeren Nader Onderzoek

| Veld                         | Waarde                                                                                                                   |
| ---------------------------- | ------------------------------------------------------------------------------------------------------------------------ |
| Datum                        |                                                                                                                          |
| Verandersignaal              | Gebruik de registratiecode van vraagsturing (VST registratietool) van het domein voor de duiding van het verandersignaal |
| Lead domein consultant       | De opdrachtnemer van het uitvoeren nader onderzoek                                                                       |
| Lead/Project Architect       |                                                                                                                          |
| Opsteller intake             | Naam 1                                                                                                                   |
| Deelnemers arch.intake       | Naam 2, Naam 3, Naam 4, Naam 5                                                                                           |
| Beschrijving verandersignaal | Cloud-agnostische Infrastructure-as-Code Bouwblokken met Radius, Crossplane en Backstage                                 |

## Proof of Concept Plan

### 1. Aanleiding

De organisatie streeft naar een gestandaardiseerde en toekomstbestendige manier om cloudinfrastructuur en platformdiensten beschikbaar te stellen aan ontwikkelteams. Hierbij bestaat de wens om afhankelijkheid van specifieke cloudleveranciers te beperken, herbruikbaarheid van platformcomponenten te vergroten en self-service dienstverlening mogelijk te maken.

Om deze doelstelling te ondersteunen wordt een Proof of Concept (PoC) uitgevoerd naar de toepasbaarheid van:

- Radius als applicatiegerichte abstractielaag;
- Crossplane als cloud-agnostische infrastructuurorkestratie- en provisioningoplossing;
- Backstage als ontwikkelaarsportaal en self-service catalogus.

De PoC richt zich nadrukkelijk op de vraag of Radius, Crossplane of een combinatie van beide technologieën het meest geschikte fundament vormt voor cloud-agnostische Infrastructure-as-Code-bouwblokken.

De eerste implementatieomgeving betreft Microsoft Azure, waarbij de oplossing zodanig wordt beoordeeld dat toekomstige ondersteuning van aanvullende cloudplatformen mogelijk blijft. Deze Proof of Concept wordt mogelijk in een later stadium uitgebreid met een extra cloud platform om de portabiliteit te beproeven.

### 2. Doelstelling

Het doel van deze PoC is vast te stellen in hoeverre Radius, Crossplane of een combinatie van beide geschikt is als fundament voor een platform-engineering aanpak waarmee:

- cloud-agnostische Infrastructure-as-Code bouwblokken kunnen worden ontwikkeld;
- platformdiensten als self-service kunnen worden aangeboden;
- beheer- en beveiligingseisen centraal kunnen worden afgedwongen;
- afhankelijkheid van specifieke cloudleveranciers wordt beperkt;
- ontwikkelteams efficiënter kunnen werken.

### 3. Scope

In scope — de volgende Azure-diensten worden als referentiebouwblokken onderzocht:

- Azure Kubernetes Service (AKS)
- Azure PostgreSQL Flexible Server
- Azure Storage Account
- Azure Key Vault

Daarnaast worden onderzocht:

- Integratie met Backstage
- Declaratieve provisioning
- Governance en policy enforcement
- Self-service gebruik door ontwikkelaars
- Beheerbaarheid en lifecycle management
- Cloud-agnostische abstrahering

Buiten scope:

- Productiegebruik
- Migratie van bestaande workloads
- Kostenoptimalisatie van Azure-diensten
- Multi-cloud implementaties buiten een validatie op conceptueel niveau

### 4. Architectuurhypothesen

De PoC valideert drie scenario's.
Scenario A — Crossplane. Crossplane vormt de primaire abstraheringslaag voor infrastructuurprovisioning en lifecyclemanagement.

Backstage → Crossplane → Azure Resources

Scenario B — Radius. Radius vormt de primaire applicatie- en infrastructuurabstractielaag.

Backstage → Radius → Azure Resources

Scenario C — Radius + Crossplane. Radius verzorgt applicatiemodellering en afhankelijkheden, terwijl Crossplane provisioning van cloudresources uitvoert.

Backstage → Radius → Crossplane → Azure Resources

### 5. Onderzoeksvragen

Hoofdvraag. In hoeverre bieden Radius, Crossplane of een combinatie van beide een geschikt fundament voor cloud-agnostische Infrastructure-as-Code bouwblokken die via Backstage als self-service platformdiensten kunnen worden aangeboden?

Deelvragen:

- *Cloud-agnosticiteit*
  - In hoeverre worden cloudspecifieke kenmerken afgeschermd voor ontwikkelaars?
  - Hoe eenvoudig kan een bouwblok worden gemigreerd naar een andere cloudprovider?
- *Ontwikkelaarservaring*
  - Hoe eenvoudig is het gebruik voor ontwikkelaars?
  - Hoeveel kennis van Azure is noodzakelijk?
- *Beheerbaarheid*
  - Hoe eenvoudig zijn wijzigingen en versiebeheer uit te voeren?
  - Hoe inzichtelijk zijn afhankelijkheden?
- *Security & Governance*
  - Kunnen beveiligingsrichtlijnen centraal worden afgedwongen?
  - Kunnen standaard policies worden hergebruikt?
- *Technische haalbaarheid*
  - Zijn de gewenste Azure-services realiseerbaar?
  - Zijn uitbreidingen naar aanvullende platformdiensten haalbaar?

### 6. SMART-doelstellingen

| Doel | Beschrijving | Succescriterium |
| --- | --- | --- |
| DO1 — Realisatie bouwblokken | Minimaal vier Azure-bouwblokken worden gerealiseerd en succesvol uitgerold | 4 van 4 bouwblokken operationeel |
| DO2 — Self-service provisioning | Ontwikkelaars kunnen zelfstandig bouwblokken aanvragen via Backstage | Ten minste drie bouwblokken volledig geautomatiseerd beschikbaar via Backstage |
| DO3 — Cloud-agnostische abstractie | Azure-specifieke configuratie wordt zo veel mogelijk verborgen | Minimaal 80% van de invoerparameters is cloud-onafhankelijk |
| DO4 — Governance & Security | Security- en governancevereisten worden standaard afgedwongen | 100% van de bouwblokken bevat tagging, RBAC, logging en netwerkbeveiliging |
| DO5 — Ontwikkelaarservaring | Ontwikkelaars evalueren de oplossing | Gemiddeld minimaal 7/10 op gebruiksgemak |
| DO6 — Architectuurkeuze | Een voorkeursarchitectuur wordt vastgesteld | Eén scenario behaalt minimaal 75% van de maximaal haalbare score |

### 7. Beoordelingsscorecard

Wegingsmodel

| Categorie                 | Weging |
| ------------------------- | ------ |
| Cloud-agnosticiteit       | 25%    |
| Ontwikkelaarservaring     | 20%    |
| Beheerbaarheid            | 15%    |
| Security & Governance     | 15%    |
| Backstage-integratie      | 10%    |
| Volwassenheid ecosysteem  | 10%    |
| Implementatiecomplexiteit | 5%     |
| Totaal                    | 100%   |

Scoremodel

| Score | Betekenis         |
| ----- | ----------------- |
| 1     | Onvoldoende       |
| 2     | Beperkt bruikbaar |
| 3     | Voldoende         |
| 4     | Goed              |
| 5     | Uitstekend        |

### 8. Uitwerking Beoordelingscriteria

8.1 Cloud-agnosticiteit (25%) — maximaal 15 punten

| Criterium        | Score 1                  | Score 3                     | Score 5                             |
| ---------------- | ------------------------ | --------------------------- | ----------------------------------- |
| Abstractieniveau | Vol ledig cloudspecifiek | Gedeeltelijke abstractie    | Volledig leverancier-onafhankelijk  |
| Herbruikbaarheid | Alleen Azure             | Beperkte aanpassingen nodig | Direct inzetbaar op meerdere clouds |
| Poortabiliteit   | Hoge impact              | Gemiddelde impact           | Lage impact                         |

8.2 Ontwikkelaarservaring (20%) — maximaal 15 punten
| Criterium             | Score 1 | Score 3               | Score 5               |
| --------------------- | ------- | --------------------- | --------------------- |
| Benodigde cloudkennis | Hoog    | Gemiddeld             | Minimaal              |
| Self-service          | Beperkt | Deels geautomatiseerd | Volledig self-service |
| Gebruiksgemak         | Complex | Acceptabel            | Intuïtief             |

8.3 Beheerbaarheid (15%) — maximaal 15 punten

| Criterium                | Score 1   | Score 3                      | Score 5                  |
| ------------------------ | --------- | ---------------------------- | ------------------------ |
| Versiebeheer             | Moeilijk  | Beheersbaar                  | Volledig ondersteund     |
| Lifecyclemanagement      | Handmatig | Gedeeltelijk geautomatiseerd | Volledig geautomatiseerd |
| Inzicht afhankelijkheden | Beperkt   | Acceptabel                   | Volledig inzichtelijk    |

8.4 Security & Governance (15%) — maximaal 15 punten

| Criterium                | Score 1   | Score 3      | Score 5              |
| ------------------------ | --------- | ------------ | -------------------- |
| Policy Enforcement       | Handmatig | Gedeeltelijk | Geautomatiseerd      |
| Security Baselines       | Beperkt   | Herbruikbaar | Standaard ingebouwd  |
| Compliance ondersteuning | Beperkt   | Aantoonbaar  | Volledig afdwingbaar |

8.5 Backstage-integratie (10%) — maximaal 15 punten

| Criterium              | Score 1            | Score 3      | Score 5               |
| ---------------------- | ------------------ | ------------ | --------------------- |
| Catalogusintegratie    | Geen               | Basis        | Volledig              |
| Self-Service Workflows | Handmatig          | Gedeeltelijk | Volledig              |
| Gebruikerservaring     | Losstaande tooling | Geïntegreerd | Naadloos geïntegreerd |

8.6 Volwassenheid ecosysteem (10%) — maximaal 15 punten

| Criterium    | Score 1       | Score 3   | Score 5         |
| ------------ | ------------- | --------- | --------------- |
| Community    | Klein         | Actief    | Groot           |
| Documentatie | Beperkt       | Voldoende | Uitgebreid      |
| Adoptie      | Experimenteel | Groeiend  | Breed toegepast |

8.7 Implementatiecomplexiteit (5%) — maximaal 15 punten

| Criterium   | Score 1 | Score 3    | Score 5   |
| ----------- | ------- | ---------- | --------- |
| Installatie | Complex | Gemiddeld  | Eenvoudig |
| Onderhoud   | Hoog    | Gemiddeld  | Laag      |
| Leercurve   | Steil   | Acceptabel | Beperkt   |

### 9. Op te leveren resultaten

1. Werkende PoC-omgeving op Microsoft Azure.
2. Implementatie van scenario A (Crossplane).
3. Implementatie van scenario B (Radius).
4. Implementatie van scenario C (Radius + Crossplane).
5. Integratie met Backstage.
6. Ingevulde scorecard per scenario.
7. Eindrapport met aanbeveling voor voorkeursarchitectuur.
8. High-level referentiearchitectuur voor vervolgimplementatie.

### 10. Besluitcriterium

De PoC wordt als succesvol beschouwd wanneer:

- de drie scenario's aantoonbaar zijn gevalideerd;
- minimaal vier representatieve Azure-bouwblokken zijn gerealiseerd;
- Backstage self-service provisioning ondersteunt;
- de scorecard objectief kan worden ingevuld;
- een voorkeursarchitectuur kan worden geselecteerd op basis van meetbare resultaten en vastgestelde architectuurprincipes.

## Formulier Architectuurintake
| Veld                         | Waarde                                                                                                                                                                               |
| ---------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| Betrokken divisies/staven    | Divisie / Afdeling (geanonimiseerd)                                                                                                                                                  |
| Doelarchitectuur             | *Geef aan binnen welke doelarchitectuur het verandertraject bijdraagt aan de realisatie van onderdelen in deze doelarchitectuur en neem een hyperlink op naar deze doelarchitectuur* |
| Overige gebruikte documenten | *Neem hyperlinks op naar deze overige gebruikte documenten*                                                                                                                          |

### Bedrijfsarchitectuur (Diensten, Bedrijfsfuncties, Processen en Organisatie & Management)

| Onderdeel | Nieuw / Bestaand | Impact | Beschrijving |
| --- | --- | --- | --- |
| Diensten | Nieuw ☒ / Bestaand ☐ | Geen ☒ / Laag / Middel / Hoog | Doelstelling is om te bepalen hoe de dienstverlening naar de afnemers (DevOps teams) uniform (platform/cloud agnostisch) kan worden aangeboden waarmee de zelfredzaamheid van de collega's wordt bevorderd. |
| Bedrijfsfuncties | Nieuw ☒ / Bestaand ☐ | Geen ☒ / Laag / Middel / Hoog | Er is geen impact voor de bedrijfsfuncties. |
| Processen | Nieuw ☐ / Bestaand ☒ | Geen / Laag / Middel ☒ / Hoog | Relevant wanneer ontwikkel-, beheer- en uitrolprocessen moeten worden gestandaardiseerd over meerdere cloudomgevingen. Radius biedt een uniforme manier om applicaties en onderliggende infrastructuur te definiëren en uit te rollen, waardoor processen consistenter en beter automatiseerbaar worden. Dit ligt in lijn met de reeds vastgestelde referentiearchitectuur DevOps. |
| Organisatie & Management | Nieuw ☒ / Bestaand ☐ | Geen ☒ / Laag / Middel / Hoog | Vooralsnog niet relevant. |

Oordeel startarchitectuur nodig voor Bedrijfsarchitectuur? Ja ☐ / Nee ☒

### Informatiearchitectuur (Gegevens en informatievoorziening)

| Onderdeel                                | Nieuw / Bestaand     | Impact                        | Beschrijving                                                                                                                                                                        |
| ---------------------------------------- | -------------------- | ----------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Gegevens(verzamelingen) in- en/of extern | Nieuw ☒ / Bestaand ☐ | Geen ☒ / Laag / Middel / Hoog | Tijdens de PoC wordt bepaald hoe infrastructuur op een uniforme wijze kan worden uitgerold op basis van platform/cloud agnostische bouwblokken. Hier worden geen gegevens verwerkt. |
| Master- en/of referentiegegevens         | Nieuw ☒ / Bestaand ☐ | Geen ☒ / Laag / Middel / Hoog | Tijdens de PoC wordt bepaald hoe infrastructuur op een uniforme wijze kan worden uitgerold op basis van platform/cloud agnostische bouwblokken. Hier worden geen gegevens verwerkt. |
| Informatievoorziening                    | Nieuw ☒ / Bestaand ☐ | Geen ☒ / Laag / Middel / Hoog | Tijdens de PoC wordt bepaald hoe infrastructuur op een uniforme wijze kan worden uitgerold op basis van platform/cloud agnostische bouwblokken. Hier worden geen gegevens verwerkt. |

Wanneer de uitkomst van de PoC zal resulteren in het aanbieden van aangepaste dienstverlening zal dit samen met en door de vakgroep DevOps worden gecommuniceerd.

Oordeel startarchitectuur nodig voor Informatiearchitectuur? Ja ☐ / Nee ☒

### Technische Architectuur (Software en Infrastructuur)
| Onderdeel      | Nieuw / Bestaand     | Impact                        | Beschrijving                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                              |
| -------------- | -------------------- | ----------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Software       | Nieuw ☒ / Bestaand ☐ | Geen ☒ / Laag / Middel / Hoog | De organisatie streeft naar een gestandaardiseerde en toekomstbestendige manier om cloudinfrastructuur en platformdiensten beschikbaar te stellen aan ontwikkelteams, met beperkte afhankelijkheid van specifieke cloudleveranciers, vergrote herbruikbaarheid en self-service dienstverlening. Hiervoor wordt een PoC uitgevoerd naar: Radius als applicatiegerichte abstractielaag; Crossplane als cloud-agnostische infrastructuurorkestratie- en provisioningoplossing; Backstage als ontwikkelaarsportaal en self-service catalogus. De eerste implementatieomgeving betreft Microsoft Azure; in een later stadium wordt een 2e onafhankelijke hyperscaler (mogelijk STACKIT) toegevoegd aan de PoC. |
| Infrastructuur | Nieuw ☒ / Bestaand ☐ | Geen ☒ / Laag / Middel / Hoog | Voor het bouwen van de PoC-omgevingen wordt binnen de bestaande Organisatie X Microsoft Azure tenant gebruikgemaakt van opzichzelfstaande Azure Subscriptions (Disconnected Subscription) die geen relatie hebben met overige op Microsoft Azure ondergebrachte workloads. Voor het uitvoeren van de PoC wordt ook gebruikgemaakt van Azure Kubernetes Services voor de hosting van Radius, Crossplane en Backstage.                                                                                                                                                                                                                                                                                      |

Oordeel startarchitectuur nodig voor Technische architectuur? Ja ☐ / Nee ☐ — *in het origineel is geen vakje aangevinkt.*

### Informatiebeveiliging en -beheer
| Onderdeel             | Nieuw / Bestaand     | Impact                        | Beschrijving                                                                                                                                                                                        |
| --------------------- | -------------------- | ----------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Informatiebeveiliging | Nieuw ☒ / Bestaand ☐ | Geen ☒ / Laag / Middel / Hoog | Er worden voor deze PoC geen gegevens gebruikt.                                                                                                                                                     |
| Informatiebeheer      | Nieuw ☒ / Bestaand ☐ | Geen ☒ / Laag / Middel / Hoog | Alle te implementeren omgevingen en resources worden middels Infrastructure as Code uitgerold. Deze Infrastructure as Code wordt opgeslagen binnen de GitHub Enterprise omgeving van Organisatie X. |

Oordeel startarchitectuur nodig voor Inf.bev. en -beheer? Ja ☐ / Nee ☒

### Conclusie Architectuurintake

| Vraag                                        | Antwoord                                                     |
| -------------------------------------------- | ------------------------------------------------------------ |
| Startarchitectuur nodig?                     | Ja ☐ / Nee ☒                                             |
| Behandeling in AB nodig?                     | Ja ☒ / Nee ☐                                             |
| Planning behandeling StartArchitectuur in AB |                                                              |
| Benodigde resources voor SA                  | Naam/functie: 1. — 2. — 3. — · Ingeschatte inspanning: L/M/H |

### Instructie

1. Dit formulier wordt door de architecten in het vraagsturingsproces gebruikt voor het beoordelen van de architectuurimpact van een verandersignaal — waarvoor een nader onderzoek wordt gevraagd (VST05A-Uitvoeren Nader Onderzoek). Hierin is de volgende tekst opgenomen als kader: "De architect (onderdeel van het vraagsturingsteam) voegt altijd een specifieke paragraaf toe over architectuurprincipes en oplossingsrichtingen. · De architect toetst de oplossingsrichtingen aan de leidende architecturele kaders en bepaalt of er een Start Architectuur (SA) dient te komen". Indien er een startarchitectuur nodig is, wordt deze gemaakt door de architecten in VST06-Opstellen Veranderopdracht(en).
2. Dit formulier is niet bedoeld als invuloefening, maar is bedoeld als hulpmiddel om gericht inzicht in de inhoud van een verandertraject te verkrijgen. Hierin wordt bepaald waar het architectuurzwaartepunt ligt en wordt inzicht gegeven in wie hierbij nodig zijn.
3. Indien op één van de onderdelen impact is op de architectuur wordt te allen tijde een startarchitectuur opgesteld. Die onderdelen die geen architectuurimpact hebben kunnen dan kort beschreven worden en dienst doen als ondersteuning van het onderdeel dat wel impact heeft.
4. De architectuurintake kan tevens dienen als 'Ontheffing SA'.

### Verrijking Architectuurintake

Extra ruimte om de conclusies van de architectuurintake nader te kunnen onderbouwen.
