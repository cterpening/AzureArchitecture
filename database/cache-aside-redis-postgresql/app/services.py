"""Azure clients use managed identity and the two private service hostnames."""
from functools import lru_cache
import os

import certifi
from azure.identity import DefaultAzureCredential
import psycopg
from redis import Redis
from redis.backoff import NoBackoff
from redis.retry import Retry
from redis_entraid.cred_provider import create_from_default_azure_credential


@lru_cache
def identity():
    return DefaultAzureCredential()


def database():
    token = identity().get_token("https://ossrdbms-aad.database.windows.net/.default")
    return psycopg.connect(password=token.token, sslmode="verify-full",
                           sslrootcert=certifi.where(), connect_timeout=3,
                           options="-c statement_timeout=4000 -c lock_timeout=2000")


@lru_cache
def cache():
    provider = create_from_default_azure_credential(("https://redis.azure.com/.default",))
    return Redis(host=os.environ["REDIS_HOST"], port=10000, ssl=True,
                 credential_provider=provider, decode_responses=True,
                 retry=Retry(NoBackoff(), 0), socket_timeout=0.5, socket_connect_timeout=0.5)
