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

Vulnerability classes the security reviewer looks for in the diff, at the high risk level.

- **Unsafe deserialization.** A model or a dataset is loaded through `pickle`, `joblib` or `torch.load` without `weights_only`, from an untrusted source.
- **Exposed personal data.** A log, a chart or an output file contains personal data from the input dataset.
- **Query built from input.** A parameter enters an SQL query by concatenation.
- **Sensitive data versioned.** A private dataset or a heavy model is committed to the repository.
- **Secret in a notebook.** An API key is written in a notebook cell or in its saved output.

## Deliverable

This type has no default deliverable. The project writes the `deliverable` job in `release.yml`, which builds the model or the dataset it distributes. As long as the project has not written it, this job fails and the release is not created.

## Prerequisites

Python and uv. For GPU training: the driver and the CUDA version the library requires.
