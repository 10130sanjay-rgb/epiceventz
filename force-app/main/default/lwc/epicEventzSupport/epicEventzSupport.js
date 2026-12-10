import { LightningElement, api } from 'lwc';
import answerSupportQuestion from '@salesforce/apex/CheckInController.answerSupportQuestion';

const TOPICS = [
    { label: 'Finding an event', question: 'How do I find an event?', icon: 'utility:event' },
    { label: 'Waitlist offers', question: 'How do waitlist offers work?', icon: 'utility:queue' },
    { label: 'Refunds and cancellations', question: 'How do refunds work?', icon: 'utility:undo' },
    { label: 'Ticket and check-in status', question: 'What is my ticket status?', icon: 'utility:scan' }
];

export default class EpicEventzSupport extends LightningElement {
    @api attendeeId;
    question = '';
    answer;
    loading = false;
    topics = TOPICS;

    handleQuestionChange(event) {
        this.question = event.detail.value;
    }

    handleKeyup(event) {
        if (event.key === 'Enter') {
            this.askQuestion();
        }
    }

    chooseTopic(event) {
        this.question = event.currentTarget.dataset.question;
        this.askQuestion();
    }

    async askQuestion() {
        this.loading = true;
        try {
            this.answer = await answerSupportQuestion({ question: this.question });
        } catch (error) {
            this.answer = error.body?.message || 'Support is temporarily unavailable. Please try again.';
        } finally {
            this.loading = false;
        }
    }
}
