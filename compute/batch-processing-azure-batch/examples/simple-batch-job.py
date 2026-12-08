#!/usr/bin/env python3
"""
Simple Azure Batch Job Submission Example

This script demonstrates how to submit a simple batch job to Azure Batch.
It creates a job, adds tasks, and monitors their completion.

Prerequisites:
- python -m pip install -r requirements.txt
- Set environment variables for authentication
"""

import argparse
import datetime
import os
import re
import sys
import time
from typing import List

from azure.batch import BatchServiceClient
from azure.batch.batch_auth import SharedKeyCredentials
from azure.batch import models
from azure.storage.blob import (
    BlobSasPermissions, BlobServiceClient, ContainerSasPermissions,
    generate_blob_sas, generate_container_sas,
)
from msrest.exceptions import ClientException


class BatchJobManager:
    """Manages Azure Batch job submission and monitoring."""
    
    def __init__(
        self,
        batch_account_name: str,
        batch_account_key: str,
        batch_account_url: str,
        storage_account_name: str = None,
        storage_account_key: str = None
    ):
        """Initialize the Batch Job Manager."""
        # Create Batch client
        credentials = SharedKeyCredentials(batch_account_name, batch_account_key)
        self.batch_client = BatchServiceClient(credentials, batch_account_url)
        
        self.blob_client = None
        if storage_account_name and storage_account_key:
            self.blob_client = BlobServiceClient(
                f"https://{storage_account_name}.blob.core.windows.net", storage_account_key
            )
    
    def create_job(self, job_id: str, pool_id: str) -> None:
        """Create a new batch job."""
        if not re.fullmatch(r"[a-zA-Z0-9_-]{1,64}", pool_id):
            raise ValueError("Provide the Batch pool name (Terraform output batch_pool_name).")
        print(f"Creating job [{job_id}]...")
        
        job = models.JobAddParameter(
            id=job_id,
            pool_info=models.PoolInformation(pool_id=pool_id),
            on_all_tasks_complete=models.OnAllTasksComplete.no_action
        )
        
        try:
            self.batch_client.job.add(job)
            print(f"Job [{job_id}] created successfully")
        except models.BatchErrorException as err:
            if err.error.code == "JobExists":
                existing = self.batch_client.job.get(job_id)
                if (existing.state != models.JobState.active or not existing.pool_info
                        or (existing.pool_info.pool_id or "").lower() != pool_id.lower()):
                    raise ValueError(f"Job [{job_id}] is not active on pool [{pool_id}].") from err
                print(f"Reusing active job [{job_id}] on pool [{pool_id}]")
            else:
                raise
    
    def add_tasks(
        self,
        job_id: str,
        task_count: int,
        command_template: str = None
    ) -> None:
        """Add tasks to the job."""
        if task_count < 1:
            raise ValueError("Task count must be positive.")
        print(f"Adding {task_count} tasks to job [{job_id}]...")
        
        if command_template is None:
            command_template = "/bin/bash -c 'echo Task {task_id} running on $(hostname); sleep 10; echo Task {task_id} completed'"
        
        tasks = []
        for i in range(task_count):
            task_id = f"task-{i:04d}"
            command = command_template.format(task_id=task_id, task_number=i)
            
            task = models.TaskAddParameter(
                id=task_id,
                command_line=command,
                user_identity=models.UserIdentity(
                    auto_user=models.AutoUserSpecification(
                        scope=models.AutoUserScope.task,
                        elevation_level=models.ElevationLevel.non_admin
                    )
                )
            )
            tasks.append(task)
        
        # Add tasks in batches
        batch_size = 100
        for i in range(0, len(tasks), batch_size):
            batch = tasks[i:i + batch_size]
            try:
                self.batch_client.task.add_collection(job_id, batch)
                print(f"Added tasks {i} to {min(i + batch_size, len(tasks))}")
            except models.BatchErrorException as err:
                print(f"Error adding tasks: {err}")
                raise
        
        print(f"Successfully added {task_count} tasks")
    
    def add_task_with_resource_files(
        self,
        job_id: str,
        task_id: str,
        command: str,
        input_files: List[str],
        container_name: str = "input"
    ) -> None:
        """Add a task with resource files from blob storage."""
        if self.blob_client is None:
            raise ValueError("Provide storage account credentials to use blob resource files.")
        resource_files = []
        
        for file_path in input_files:
            blob_name = os.path.basename(file_path)
            blob_client = self.blob_client.get_blob_client(
                container=container_name,
                blob=blob_name
            )
            
            token = generate_blob_sas(
                account_name=self.blob_client.account_name, container_name=container_name,
                blob_name=blob_name, account_key=self.blob_client.credential.account_key,
                permission=BlobSasPermissions(read=True),
                expiry=datetime.datetime.now(datetime.timezone.utc) + datetime.timedelta(days=1),
            )
            
            resource_file = models.ResourceFile(
                http_url=f"{blob_client.url}?{token}",
                file_path=blob_name
            )
            resource_files.append(resource_file)
        
        task = models.TaskAddParameter(
            id=task_id,
            command_line=command,
            resource_files=resource_files
        )
        
        self.batch_client.task.add(job_id, task)
        print(f"Added task [{task_id}] with {len(resource_files)} resource files")
    
    def add_task_with_output_files(
        self,
        job_id: str,
        task_id: str,
        command: str,
        output_container: str = "output"
    ) -> None:
        """Add a task that uploads output files to blob storage."""
        if self.blob_client is None:
            raise ValueError("Provide storage account credentials to upload task output.")
        container_client = self.blob_client.get_container_client(output_container)
        token = generate_container_sas(
            account_name=self.blob_client.account_name, container_name=output_container,
            account_key=self.blob_client.credential.account_key,
            permission=ContainerSasPermissions(write=True),
            expiry=datetime.datetime.now(datetime.timezone.utc) + datetime.timedelta(days=1),
        )
        
        output_file = models.OutputFile(
            file_pattern="../stdout.txt",
            destination=models.OutputFileDestination(
                container=models.OutputFileBlobContainerDestination(
                    container_url=f"{container_client.url}?{token}",
                    path=f"{task_id}/stdout.txt"
                )
            ),
            upload_options=models.OutputFileUploadOptions(
                upload_condition=models.OutputFileUploadCondition.task_completion
            )
        )
        
        task = models.TaskAddParameter(
            id=task_id,
            command_line=command,
            output_files=[output_file]
        )
        
        self.batch_client.task.add(job_id, task)
        print(f"Added task [{task_id}] with output file configuration")
    
    def monitor_tasks(self, job_id: str, timeout_minutes: int = 30) -> bool:
        """Monitor task completion."""
        print(f"Monitoring tasks in job [{job_id}]...")
        
        deadline = time.monotonic() + timeout_minutes * 60
        
        while True:
            tasks = list(self.batch_client.task.list(job_id))
            
            incomplete_tasks = [
                task for task in tasks
                if task.state != models.TaskState.completed
            ]
            
            completed_count = len(tasks) - len(incomplete_tasks)
            print(f"Progress: {completed_count}/{len(tasks)} tasks completed")
            
            if tasks and not incomplete_tasks:
                failed = []
                for task in tasks:
                    info = task.execution_info
                    if (not info or info.failure_info or info.result == models.TaskExecutionResult.failure
                            or info.exit_code not in (None, 0)
                            or (info.result != models.TaskExecutionResult.success and info.exit_code is None)):
                        failed.append(task.id)
                if failed:
                    print(f"Failed or unconfirmed tasks: {', '.join(failed)}", file=sys.stderr)
                    return False
                print("All tasks succeeded")
                return True
            
            # Show task states
            state_counts = {}
            for task in tasks:
                state = getattr(task.state, "value", task.state)
                state_counts[state] = state_counts.get(state, 0) + 1
            
            print(f"Task states: {state_counts}")
            
            remaining = deadline - time.monotonic()
            if remaining <= 0:
                print(f"Timed out waiting for tasks in job [{job_id}].", file=sys.stderr)
                return False
            time.sleep(min(10, remaining))
    
    def get_task_results(self, job_id: str) -> None:
        """Get and display task results."""
        print(f"\nTask Results for job [{job_id}]:")
        print("-" * 80)
        
        tasks = list(self.batch_client.task.list(job_id))
        
        for task in tasks:
            print(f"\nTask: {task.id}")
            print(f"  State: {task.state}")
            print(f"  Exit Code: {task.execution_info.exit_code if task.execution_info else 'N/A'}")
            
            if task.execution_info and task.execution_info.failure_info:
                print(f"  Failure: {task.execution_info.failure_info.message}")
            
            if task.state != models.TaskState.completed:
                continue
            try:
                chunks = self.batch_client.file.get_from_task(
                    job_id, task.id, "stdout.txt",
                    models.FileGetFromTaskOptions(ocp_range="bytes=0-799"),
                )
                preview = b"".join(chunks).decode("utf-8", errors="replace")[:200]
                print(f"  Output: {preview}")
            except (ClientException, OSError) as err:
                print(f"  stdout.txt unavailable for {task.id}: {err}", file=sys.stderr)
    
    def cleanup_job(self, job_id: str) -> None:
        """Delete the job."""
        print(f"Deleting job [{job_id}]...")
        self.batch_client.job.delete(job_id)
        print(f"Deletion requested for job [{job_id}]")


def main(argv=None):
    """Main execution function."""
    # Get configuration from environment variables
    batch_account_name = os.getenv("BATCH_ACCOUNT_NAME")
    batch_account_key = os.getenv("BATCH_ACCOUNT_KEY")
    batch_account_url = os.getenv("BATCH_ACCOUNT_URL")
    storage_account_name = os.getenv("STORAGE_ACCOUNT_NAME")
    storage_account_key = os.getenv("STORAGE_ACCOUNT_KEY")
    
    parser = argparse.ArgumentParser(description="Submit Azure Batch job")
    parser.add_argument("--job-id", required=True, help="Job ID")
    parser.add_argument("--pool-id", required=True, help="Batch pool name")
    parser.add_argument("--task-count", type=int, default=10, help="Number of tasks")
    parser.add_argument("--command", help="Task command template")
    parser.add_argument("--monitor", action="store_true", help="Monitor task completion")
    parser.add_argument("--timeout-minutes", type=int, default=30, help="Maximum time to monitor tasks")
    parser.add_argument("--cleanup", action="store_true", help="Wait for success and delete the job")
    
    args = parser.parse_args(argv)
    if args.task_count < 1 or args.timeout_minutes < 1:
        parser.error("--task-count and --timeout-minutes must be positive")
    if not all([batch_account_name, batch_account_key, batch_account_url]):
        parser.error("Set BATCH_ACCOUNT_NAME, BATCH_ACCOUNT_KEY and BATCH_ACCOUNT_URL")
    
    # Create job manager
    manager = BatchJobManager(
        batch_account_name=batch_account_name,
        batch_account_key=batch_account_key,
        batch_account_url=batch_account_url,
        storage_account_name=storage_account_name,
        storage_account_key=storage_account_key
    )
    
    try:
        # Create job
        manager.create_job(args.job_id, args.pool_id)
        
        # Add tasks
        manager.add_tasks(
            job_id=args.job_id,
            task_count=args.task_count,
            command_template=args.command
        )
        
        # Batch treats an empty job as complete. Enable termination after submitting all tasks.
        manager.batch_client.job.patch(
            args.job_id, models.JobPatchParameter(on_all_tasks_complete=models.OnAllTasksComplete.terminate_job)
        )
        if args.monitor or args.cleanup:
            success = manager.monitor_tasks(args.job_id, args.timeout_minutes)
            manager.get_task_results(args.job_id)
            if not success:
                return 1
        
        # Cleanup if requested
        if args.cleanup:
            manager.cleanup_job(args.job_id)
        
        print("\nJob submission completed successfully!")
        return 0
        
    except Exception as e:
        print(f"Error: {e}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())

# Made with Bob
