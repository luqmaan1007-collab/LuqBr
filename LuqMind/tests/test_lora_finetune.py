import unittest

import pytest

torch = pytest.importorskip("torch")
from torch import nn

from luqmind.lora_finetune import LoRALinear, merge_lora


class LoRATests(unittest.TestCase):
    def test_adapter_starts_as_identity_and_merges(self):
        torch.manual_seed(7)
        base = nn.Linear(6, 4)
        layer = LoRALinear(base, rank=2, alpha=4, dropout=0)
        sample = torch.randn(3, 6)
        before = layer(sample)
        self.assertTrue(torch.allclose(before, base(sample)))
        with torch.no_grad():
            layer.lora_b.normal_()
        expected = layer(sample)
        wrapper = nn.Sequential(layer)
        merge_lora(wrapper)
        actual = wrapper[0](sample)
        self.assertTrue(torch.allclose(actual, expected, atol=1e-6, rtol=1e-5))
        self.assertIsInstance(wrapper[0], nn.Linear)


if __name__ == "__main__":
    unittest.main()
