# Azure Machine Learning Studio

Pattern #219 — Azure Machine Learning Workspace with supporting infrastructure for model training and deployment.

## Resources Deployed

| Resource | Description |
|---|---|
| `azurerm_machine_learning_workspace` | AML Workspace |
| `azurerm_storage_account` | Default datastore |
| `azurerm_key_vault` | Secrets store |
| `azurerm_application_insights` | Experiment tracking |

## Usage

```bash
terraform init -backend=false
terraform validate
terraform plan
```
