# salesforce-custom-mcp

Custom Apex actions exposed as Salesforce MCP tools.

## Flow MCP

| Class | Role |
| --- | --- |
| `FlowManagerMCP` | Invocable action ("Manage Salesforce Flow") that the MCP server exposes |
| `FlowManager` | Calls the Tooling API through the `Salesforce_Tooling` named credential |

### Inputs

| Input | Required | Description |
| --- | --- | --- |
| `methodName` | Yes | `get`, `create` or `update` |
| `flowName` | Yes | Flow API name |
| `flowDefinition` | For `create` and `update` | Flow metadata as a JSON string |

Outputs: `success`, `message`, `flowId` and `flowDefinition` (returned by `get`).

`update` overwrites the latest version if it is a Draft. Otherwise it adds a new version.

> **Caution:** the `status` in `flowDefinition` is sent as is, so a `create` or `update` can activate a flow. Test in a sandbox or developer org, and give access only to trusted admins.

## Setup

`FlowManager` calls back into the same org, so it needs an External Client App (`Self rest`), an External Credential and a Named Credential.

The steps below use the OAuth 2.0 Browser Flow. Compare them with your org's settings, which are not stored in this repo.

Replace `<MY_DOMAIN>` with your org's My Domain URL. **Never commit the Consumer Key or Secret. This repo is public.**

### 1. External Client App

Setup → **External Client App Manager** → New:

- Name: `Self rest`
- Enable OAuth
- Callback URL: a temporary value such as `https://localhost/callback` (replaced in step 2)
- Scopes: `Manage user data via APIs (api)` and `Perform requests at any time (refresh_token, offline_access)`
- Keep **Require PKCE** enabled

Save, then copy the Consumer Key and Secret from **Settings → OAuth Settings**.

### 2. External Auth Identity Provider

Setup → **Named Credentials** → **External Auth Identity Providers** → New:

- Protocol: OAuth 2.0, Flow: Authorization Code (Browser Flow)
- Client ID and Secret: from step 1
- Authorize endpoint: `<MY_DOMAIN>/services/oauth2/authorize`
- Token endpoint: `<MY_DOMAIN>/services/oauth2/token`
- Enable **Use Proof Key for Code Exchange (PKCE)**

Save, copy the Callback URL, and paste it into the `Self rest` app.

### 3. External Credential

Setup → **Named Credentials** → **External Credentials** → New:

- Protocol: OAuth 2.0, Flow: Browser Flow
- Identity Provider: the one from step 2
- Add a principal with Identity Type **Named Principal**

### 4. Principal access

In a permission set (or profile), open **External Credential Principal Access** and enable the principal. Assign it to every user who will run the tool. Those users also need access to both Apex classes and read access to **User External Credentials**.

### 5. Named Credential

Setup → **Named Credentials** → New:

- Name: `Salesforce_Tooling` (must match exactly, the code refers to it)
- URL: `<MY_DOMAIN>`
- External Credential: the one from step 3
- Enable **Generate Authorization Header**

### 6. Authenticate

Open the External Credential, choose **Authenticate** on the principal, log in as a user who can manage flows, and click **Allow**.

## Deploy

```bash
sf org login web --alias my-org
sf project deploy start --source-dir force-app --target-org my-org
```

Then add the **Manage Salesforce Flow** Apex action as a tool on your custom MCP server.

## Verify

Run `get` with a flow name that does not exist. A `Flow not found` message means the callout and authentication work.

## Reference

- [Set up browser flow between orgs](https://developer.salesforce.com/docs/platform/sf-connect-dev-guide/guide/sf-connect-xorg-set-up-sub-org-bf.html)
