# DevOps with Docker, Fall 2026 - Security and Optimization

## Official images

- Official images at [https://github.com/docker-library/official-images](https://github.com/docker-library/official-images)

## Superuser bad

- shouldn't be running as superuser

## Tips 

- Use  `--digests` like `docker pull ubuntu:24.04 && docker image ls --digests` to check the digests hash ex [https://git.launchpad.net/cloud-images/+oci/ubuntu-base/tree/Dockerfile?h=jammy-22.04](https://git.launchpad.net/cloud-images/+oci/ubuntu-base/tree/Dockerfile?h=jammy-22.04)
- Use `history` for ex `docker image history --no-trunc ubuntu:24.04` // returns no such image

