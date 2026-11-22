// 入力時の試算だけを担当。保存可否は必ずサーバー側で再検証する。
(() => {
  const yen = (n) => Number.isFinite(n) ? new Intl.NumberFormat('ja-JP').format(n) + '円' : '—';
  const quantity = document.querySelector('[data-quantity-input]');
  const total = document.querySelector('[data-reference-total]');
  if (quantity && total) {
    const update = () => { const n = Number(quantity.value); total.textContent = Number.isSafeInteger(n) && n > 0 ? yen(n * Number(quantity.dataset.unitPrice)) : '—'; };
    quantity.addEventListener('input', update); update();
  }
  const approval = document.querySelector('[data-approval-input]');
  const approvalPreview = document.querySelector('[data-approval-preview]');
  if (approval && approvalPreview) {
    const update = () => { const n = Number(approval.value); approvalPreview.textContent = approval.value !== '' && Number.isSafeInteger(n) && n >= 0 ? yen(Number(approval.dataset.remaining) - n) : '—'; };
    approval.addEventListener('input', update); update();
  }
  const actual = document.querySelector('[data-actual-input]');
  const purchasePreview = document.querySelector('[data-purchase-preview]');
  const approvalWarning = document.querySelector('[data-approval-warning]');
  if (actual && purchasePreview && approvalWarning) {
    const update = () => {
      const n = Number(actual.value), approved = Number(actual.dataset.approvedAmount);
      if (actual.value === '' || !Number.isSafeInteger(n) || n < 0) { purchasePreview.textContent = '—'; approvalWarning.textContent = '0以上の整数を入力してください'; return; }
      const difference = n - approved;
      approvalWarning.textContent = difference > 0 ? '当初承認額を' + yen(difference) + '超過しています（購入記録は可能）' : '当初承認額との差額: ' + (difference > 0 ? '+' : '') + yen(difference);
      const remaining = Number(actual.dataset.currentRemaining) + approved - n;
      purchasePreview.textContent = yen(remaining) + (remaining < 0 ? '（予算超過 ' + yen(-remaining) + '）' : '');
    };
    actual.addEventListener('input', update); update();
  }
  document.querySelectorAll('form[data-confirm]').forEach(form => {
    form.addEventListener('submit', event => {
      if (!window.confirm(form.dataset.confirm)) event.preventDefault();
    });
  });
  const budget = document.querySelector('[data-budget-amount-input]');
  const budgetPreview = document.querySelector('[data-budget-edit-preview] strong');
  if (budget && budgetPreview) {
    const update = () => { const n = Number(budget.value), remaining = n - Number(budget.dataset.usage); budgetPreview.textContent = budget.value !== '' && Number.isSafeInteger(n) && n >= 0 ? yen(remaining) + (remaining < 0 ? '（予算超過）' : '') : '—'; };
    budget.addEventListener('input', update); update();
  }
})();
