# API Center private deployment

This repository is a demonstration of how to deploy an Azure API Center solution with a custom domain name for both the portal and the data endpoint of API Center.

The template will deploy the following Azure Resources:

* Virtual Network with two subnets
* Application Gateway deployed to a subnet
* Public IP attached to the Application Gateway
* Static Web Application for hosting self-hosted API Center Portal
  * Private Endpoint connected to subnet

## Architecture

There are two possible deployment modes. One where we deploy an API Center with the Managed Portal behind an Application Gateway to provide the custom domain name. The other one will be an API Center with a Static Web Application with private endpoint behind an Application Gateway.

![Architecture](architecture/architecture.png)

## Certificates

The solution requires 3 pfx-files to be present in `infra/certificates`. These should have the following names:

* dataPlane.pfx: for the custom domain of your API Center data plane.
* portal.pfx: for the custom domain of the Managed Portal
* selfhosted-portal.pfx: for the custom domain of the self-hosted Portal

If you don't use one of the portals then there should still be a pfx file. The file won't be required, but it's just needed for the deployment time.

## Deployment

1. Ensure that you put the certificates you would like to use in `/infra/certificates`.
2. Run `azd up`. This will setup the environment and run the deployment.
3. After provisioning you will get back the IP of the Application Gateway and the configured hostenames. Ensure that you create DNS entries for these in the DNS server of your domain.
