"""One connection pool per worker process."""
import os
from functools import lru_cache

from azure.cosmos import CosmosClient
from azure.identity import DefaultAzureCredential
from redis import Redis
from redis_entraid.cred_provider import create_from_default_azure_credential


@lru_cache
def database():
    client = CosmosClient(os.environ["COSMOS__accountEndpoint"], credential=DefaultAzureCredential())
    return client.get_database_client("catalog")


@lru_cache
def cache():
    provider = create_from_default_azure_credential(("https://redis.azure.com/.default",))
    return Redis(host=os.environ["REDIS_HOST"], port=10000, ssl=True, decode_responses=True,
                 credential_provider=provider, socket_timeout=2, socket_connect_timeout=2)
