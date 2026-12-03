# Type: data-ml

Data processing, analysis or machine learning.

## Test layers

- Unit: the transformation functions, on small data written in the test (`pytest`).
- Integration: the pipeline on a small, frozen and versioned dataset. The test compares the output to an expected output, with a fixed seed (`pytest`).
- Functional: not applicable.

## Default manual test

Run the processing on a real sample (`uv run python -m <module>`), then look at the outputs (tables, charts) by hand.

## CODING_STANDARDS.md sections

- **Leak between training and test.** Rows of the test set are used for training or for scaling.
- **Non-reproducible result.** Two runs on the same data give different outputs, for lack of a seed or a pinned version.
- **Missing data ignored.** Null or outlier values pass without a check and skew the computations.
- **Sensitive data versioned.** A private dataset or a heavy model is committed to the repository.

## Security

Vulnerability classes that `reviewer-security` looks for in a diff at the high risk level, and that the security audit looks for in the whole project. Each class starts with its slug, which a finding copies into its `Class` line. The domain files of the `Domains:` line (`references/security/domains/`) add their classes, with the domains the project's `harness.md` declares.

- `unsafe-deserialization` **Unsafe deserialization.** Data from an untrusted source is loaded through a format that runs code (`pickle`, `yaml.load` without a safe loader, Java serialization).
- `unsafe-model-load` **Model loaded with code execution.** A model or a checkpoint is loaded through `joblib`, `torch.load` without `weights_only` or `trust_remote_code=True`, from a source that is not the project's.
- `personal-data-exposure` **Exposed personal data.** A log, a chart, a notebook output or an output file contains personal data from the input dataset.
- `sql-injection` **Query built from input.** Request input enters an SQL, NoSQL or search query by concatenation, without a bound parameter.
- `sensitive-data-versioned` **Sensitive data versioned.** A private dataset or a heavy model is committed to the repository.
- `secret-in-notebook` **Secret in a notebook.** An API key is written in a notebook cell or in its saved output.
- `training-data-poisoning` **Training data from an open source.** The pipeline trains on data anyone can write (scraped pages, user uploads) without a filter or provenance check, and the model's behaviour changes for others.

Domains: supply-chain

## Deliverable

This type has no default deliverable. The project writes the `deliverable` job in `release.yml`, which builds the model or the dataset it distributes. As long as the project has not written it, this job fails and the release is not created.

## Prerequisites

Python and uv. For GPU training: the driver and the CUDA version the library requires.
