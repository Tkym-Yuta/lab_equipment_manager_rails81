import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["input", "remaining", "warning", "approvalWarning"]

  static values = {
    mode: String,
    unit: String,
    base: String,
    approved: String
  }

  connect() {
    this.update()
  }

  update() {
    const input = this.parseInput(this.inputTarget.value)

    if (input === null) {
      this.clearPreview()
      return
    }

    if (this.modeValue === "reference") {
      this.updateReference(input)
    } else if (this.modeValue === "approval") {
      this.updateApproval(input)
    } else if (this.modeValue === "purchase") {
      this.updatePurchase(input)
    }
  }

  updateReference(quantity) {
    if (quantity < 1n) {
      this.clearPreview()
      return
    }

    const unitPrice = this.parseSignedInteger(this.unitValue)

    if (unitPrice === null) {
      this.clearPreview()
      return
    }

    this.remainingTarget.textContent = this.formatYen(unitPrice * quantity)
  }

  updateApproval(amount) {
    const remaining = this.parseSignedInteger(this.baseValue)

    if (remaining === null) {
      this.clearPreview()
      return
    }

    const predictedRemaining = remaining - amount

    this.remainingTarget.textContent = this.formatYen(predictedRemaining)

    if (predictedRemaining < 0n) {
      this.showWarning("承認すると予算が不足する見込みです。")
    } else {
      this.hideWarning()
    }
  }

  updatePurchase(actualAmount) {
    const remaining = this.parseSignedInteger(this.baseValue)
    const approvedAmount = this.parseSignedInteger(this.approvedValue)

    if (remaining === null || approvedAmount === null) {
      this.clearPreview()
      return
    }

    // 確保中の承認額を戻し、実購入額を差し引く
    const predictedRemaining = remaining + approvedAmount - actualAmount

    this.remainingTarget.textContent = this.formatYen(predictedRemaining)

    if (predictedRemaining < 0n) {
      this.showWarning(
        `年度予算を${this.formatYen(-predictedRemaining)}超過する見込みです。`
      )
    } else {
      this.hideWarning()
    }

    if (this.hasApprovalWarningTarget) {
      const difference = actualAmount - approvedAmount

      if (difference > 0n) {
        this.approvalWarningTarget.textContent =
          `承認額を${this.formatYen(difference)}超過しています。`
        this.approvalWarningTarget.hidden = false
      } else {
        this.approvalWarningTarget.hidden = true
      }
    }
  }

  parseInput(value) {
    // 画面上の予想計算では0以上の整数のみを受け付ける
    if (!/^\d+$/.test(value)) return null

    const number = BigInt(value)

    if (number > 2147483647n) return null

    return number
  }

  parseSignedInteger(value) {
    if (!/^-?\d+$/.test(value)) return null

    return BigInt(value)
  }

  formatYen(value) {
    return `${new Intl.NumberFormat("ja-JP").format(value)}円`
  }

  showWarning(message) {
    if (!this.hasWarningTarget) return

    this.warningTarget.textContent = message
    this.warningTarget.hidden = false
  }

  hideWarning() {
    if (!this.hasWarningTarget) return

    this.warningTarget.hidden = true
  }

  clearPreview() {
    this.remainingTarget.textContent = "—"
    this.hideWarning()

    if (this.hasApprovalWarningTarget) {
      this.approvalWarningTarget.hidden = true
    }
  }
}